import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fixnum/fixnum.dart';
import 'package:grpc/grpc.dart';

import '../../app_paths.dart';
import '../../hiddify/generated/v2/hcommon/common.pb.dart';
import '../../hiddify/generated/v2/hcore/hcore.pb.dart';
import '../../hiddify/generated/v2/hcore/hcore_service.pbgrpc.dart';
import '../../l10n.dart';
import '../../models.dart';
import '../../settings.dart';
import '../core_contract.dart';
import 'hiddify_config.dart';
import 'hiddify_models.dart';
import 'hiddify_settings.dart';

/// Hiddify-core implementation of [CoreBackend] for desktop platforms.
///
/// The Windows build uses one engine process for everything: profile parsing,
/// settings, the running tunnel and the automatic server groups.  It is
/// started lazily on the first operation that needs it and is killed together
/// with the app (the core also watches our pid and exits if we disappear).
class HiddifyDesktopCore implements CoreBackend {
  HiddifyDesktopCore(this.paths, {L Function()? l10n}) : _l10n = l10n;

  final AppPaths paths;
  final L Function()? _l10n;

  L get _l => _l10n?.call() ?? const L(AppLanguage.ru);

  Process? _process;
  ClientChannel? _channel;
  CoreClient? _client;
  Future<CoreClient>? _starting;
  final _exitController = StreamController<void>.broadcast();
  final List<String> _recentLogs = [];

  Stream<void> get onExit => _exitController.stream;
  List<String> get recentLogs => List.unmodifiable(_recentLogs);
  bool get isStarted => _client != null;
  bool get hasProcess => _process != null;
  File get engineFile => paths.engineExe;

  Future<CoreClient> ensureStarted() {
    final existing = _client;
    if (existing != null) return Future.value(existing);
    final starting = _starting;
    if (starting != null) return starting;
    final future = _start();
    _starting = future;
    return future.whenComplete(() {
      if (identical(_starting, future)) _starting = null;
    });
  }

  Future<CoreClient> _start() async {
    if (!await engineFile.exists()) {
      throw CoreException(_l.errorEngineMissing, engineFile.path);
    }
    final secret = _randomSecret();
    final process = await Process.start(
      engineFile.path,
      [
        'core',
        '--base-dir',
        paths.coreBaseDir.path,
        '--working-dir',
        paths.coreBaseDir.path,
        '--temp-dir',
        paths.coreTempDir.path,
        '--listen',
        '127.0.0.1:0',
        '--mode',
        '3',
        '--owner-pid',
        '$pid',
      ],
      workingDirectory: paths.exeDir.path,
      environment: {...Platform.environment, 'HIDDIFY_CORE_SECRET': secret},
    );
    _process = process;

    final ready = Completer<int>();
    var port = 17078;
    final stdoutLines = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    final stderrLines = process.stderr
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    stdoutLines.listen(
      (line) {
        _addLog(line);
        if (line.startsWith('HIDDIFY_CORE_LISTEN ')) {
          final address = line.substring('HIDDIFY_CORE_LISTEN '.length).trim();
          final colon = address.lastIndexOf(':');
          final parsed = colon >= 0
              ? int.tryParse(address.substring(colon + 1))
              : null;
          if (parsed != null && parsed > 0) port = parsed;
        } else if (line.startsWith('HIDDIFY_CORE_ERROR ')) {
          if (!ready.isCompleted) {
            ready.completeError(
              CoreException(
                _l.errorCoreNotStarted,
                line.substring('HIDDIFY_CORE_ERROR '.length),
              ),
            );
          }
        } else if (line.startsWith('HIDDIFY_CORE_READY')) {
          if (!ready.isCompleted) ready.complete(port);
        }
      },
      onError: (Object error, StackTrace stack) {
        _addLog('stdout: $error');
        if (!ready.isCompleted) {
          ready.completeError(CoreException(_l.errorCoreOutput, '$error'));
        }
      },
    );
    stderrLines.listen(
      (line) {
        if (line.trim().isNotEmpty) _addLog(line);
      },
      onError: (Object error, StackTrace stack) {
        _addLog('stderr: $error');
      },
    );

    unawaited(
      process.exitCode.then((code) {
        final wasCurrent = identical(_process, process);
        if (wasCurrent) {
          _process = null;
          _client = null;
          final channel = _channel;
          _channel = null;
          if (channel != null) {
            unawaited(channel.shutdown());
          }
          _exitController.add(null);
        }
        if (!ready.isCompleted) {
          ready.completeError(
            CoreException(_l.errorCoreExitedEarly, 'exit code $code'),
          );
        }
      }),
    );

    try {
      final actualPort = await ready.future.timeout(
        const Duration(seconds: 60),
      );
      final channel = ClientChannel(
        '127.0.0.1',
        port: actualPort,
        options: const ChannelOptions(
          credentials: ChannelCredentials.insecure(),
        ),
      );
      final client = CoreClient(channel);
      // Verify that the gRPC server is really ours before exposing the client.
      await client.getSystemInfo(Empty()).timeout(const Duration(seconds: 10));
      _channel = channel;
      _client = client;
      return client;
    } catch (error) {
      _addLog('start failed: $error');
      _process?.kill();
      _process = null;
      _client = null;
      final channel = _channel;
      _channel = null;
      if (channel != null) await channel.shutdown();
      if (error is CoreException) rethrow;
      throw CoreException(_l.errorCoreStart, '$error');
    }
  }

  Future<CoreClient> get client => ensureStarted();

  @override
  Future<void> applySettings(AppSettings settings) async {
    final c = await client;
    await c
        .changeHiddifySettings(
          ChangeHiddifySettingsRequest(
            hiddifySettingsJson: buildHiddifySettingsJson(settings),
          ),
        )
        .timeout(const Duration(seconds: 10));
  }

  @override
  Future<CoreParsedProfile> parseContent(String content) async {
    final c = await client;
    final response = await c
        .parse(ParseRequest(content: content, debug: false))
        .timeout(const Duration(seconds: 20));
    if (response.responseCode != ResponseCode.OK) {
      throw CoreException(
        _l.errorParseSubscription,
        response.message.isEmpty
            ? response.responseCode.name
            : response.message,
      );
    }
    if (response.content.isEmpty) {
      throw CoreException(_l.errorSubscriptionEmpty);
    }
    final decoded = jsonDecode(response.content);
    if (decoded is! Map) {
      throw CoreException(_l.errorUnexpectedConfig);
    }
    final config = Map<String, dynamic>.from(decoded);
    return CoreParsedProfile(
      outbounds: leafOutboundsFromConfig(config),
      endpoints: endpointsFromConfig(config),
    );
  }

  @override
  Future<CoreSubscription> fetchSubscription(String url) async {
    final c = await client;
    final response = await c
        .fetchUrl(
          FetchUrlRequest(
            url: url.trim(),
            userAgent: 'MAProxy/1.0',
            timeoutMs: 30000,
          ),
        )
        .timeout(const Duration(seconds: 40));
    if (response.error != FetchUrlError.FETCH_URL_ERROR_NONE ||
        response.statusCode == 0) {
      throw CoreException(
        _l.errorDownloadSubscription,
        response.errorDetail.isNotEmpty
            ? response.errorDetail
            : response.error.name,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw CoreException(
        _l.errorSubscriptionHttp,
        'HTTP ${response.statusCode}',
      );
    }
    String? title;
    for (final header in response.headers) {
      if (header.name.toLowerCase() == 'profile-title') {
        title = _decodeProfileTitle(header.value);
      }
    }
    return CoreSubscription(
      content: utf8.decode(response.body, allowMalformed: true),
      title: title,
      via: response.via.isEmpty ? null : response.via,
    );
  }

  @override
  Future<CoreStartResult> start(List<VpnProfile> profiles, String name) async {
    final c = await client;
    final configContent = buildMergedProfileConfig(profiles);
    final response = await c
        .start(StartRequest(configContent: configContent, configName: name))
        .timeout(const Duration(seconds: 25));
    return hiddifyStartResult(response);
  }

  @override
  Future<CoreStatus> stop() async {
    final c = await client;
    final response = await c.stop(Empty()).timeout(const Duration(seconds: 2));
    return hiddifyStatus(response);
  }

  Future<void> _selectOutbound(String groupTag, String outboundTag) async {
    final c = await client;
    final response = await c
        .selectOutbound(
          SelectOutboundRequest(groupTag: groupTag, outboundTag: outboundTag),
        )
        .timeout(const Duration(seconds: 8));
    if (response.code != ResponseCode.OK) {
      throw CoreException(
        _l.errorSelectServer,
        response.message.isEmpty ? response.code.name : response.message,
      );
    }
  }

  @override
  Future<void> selectAuto() => _selectOutbound('select', 'lowest');

  @override
  Future<void> selectNode(String tag) => _selectOutbound('select', tag);

  @override
  Future<void> requestUrlTest(List<String> tags) async {
    final c = await client;
    final response = await c
        .urlTest(
          tags.isEmpty ? UrlTestRequest(tag: '') : UrlTestRequest(tags: tags),
        )
        .timeout(const Duration(seconds: 10));
    if (response.code != ResponseCode.OK) {
      throw CoreException(
        _l.errorStartCheck,
        response.message.isEmpty ? response.code.name : response.message,
      );
    }
  }

  /// Queues Hiddify's real download speed probe for one outbound tag.
  ///
  /// The RPC returns immediately; fresh results arrive in OutboundInfo
  /// (`downloadSpeed` in bytes/s, `downloadTesting`/`downloadSpeedCached`).
  @override
  Future<void> requestDownloadTest(String tag, {int size = 128 * 1024}) async {
    final c = await client;
    final response = await c
        .downloadTest(SpeedTestRequest(tag: tag, size: Int64(size)))
        .timeout(const Duration(seconds: 10));
    if (response.code != ResponseCode.OK) {
      throw CoreException(
        _l.errorStartCheck,
        response.message.isEmpty ? response.code.name : response.message,
      );
    }
  }

  /// Lightweight health probe used by the connection watchdog and resume
  /// recovery.  Returns false when the core gRPC server does not answer in
  /// time (the process may be alive but wedged).
  @override
  Future<bool> ping({Duration timeout = const Duration(seconds: 6)}) async {
    final client = _client;
    if (client == null || _process == null) return false;
    try {
      await client.getSystemInfo(Empty()).timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<CoreStatus> watchCoreInfo() async* {
    final c = await client;
    yield* c.coreInfoListener(Empty()).map(hiddifyStatus);
  }

  Stream<OutboundGroupList> _watchGroups() async* {
    final c = await client;
    yield* c.outboundsInfo(Empty());
  }

  Stream<OutboundGroupList> _watchMainGroups() async* {
    final c = await client;
    yield* c.mainOutboundsInfo(Empty());
  }

  /// Merges the two Hiddify group streams used previously and exposes only
  /// engine-neutral auto-candidate snapshots.
  @override
  Stream<CoreAutoGroup> watchAutoGroup() {
    late StreamController<CoreAutoGroup> controller;
    StreamSubscription<OutboundGroupList>? groupsSub;
    StreamSubscription<OutboundGroupList>? mainSub;
    // `outboundsInfo` is the full list (all members of every group);
    // `mainOutboundsInfo` is an optimisation that carries only the selected
    // member.  They share the same group tags, so a naive map merge lets a
    // main-list update replace the full `lowest` group with a one-item group.
    // Auto-best then compares only the current node (looks like "ping only")
    // and can bounce as the two streams alternate.  Keep them separate and
    // always prefer the full snapshot for a tag.
    final full = <String, OutboundGroup>{};
    final main = <String, OutboundGroup>{};
    var ended = 0;
    var cancelled = false;

    void emit(OutboundGroupList list, {required bool isFull}) {
      if (cancelled) return;
      for (final group in list.items) {
        (isFull ? full : main)[group.tag] = group;
      }
      final merged = <String, OutboundGroup>{...main, ...full};
      if (merged.containsKey('lowest') ||
          merged.containsKey('balance') ||
          merged.containsKey('select')) {
        controller.add(hiddifyAutoGroup(merged.values));
      }
    }

    void onDone() {
      ended++;
      if (ended >= 2) controller.close();
    }

    controller = StreamController<CoreAutoGroup>(
      onListen: () async {
        try {
          await client;
          if (cancelled) return;
          groupsSub = _watchGroups().listen(
            (list) => emit(list, isFull: true),
            onError: controller.addError,
            onDone: onDone,
          );
          mainSub = _watchMainGroups().listen(
            (list) => emit(list, isFull: false),
            onError: controller.addError,
            onDone: onDone,
          );
        } catch (error, stack) {
          if (!cancelled) controller.addError(error, stack);
        }
      },
      onCancel: () async {
        cancelled = true;
        await groupsSub?.cancel();
        await mainSub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Stream<CoreTrafficInfo> watchSystemInfo() async* {
    final c = await client;
    yield* c.getSystemInfoStream(Empty()).map(hiddifyTraffic);
  }

  @override
  Future<void> shutdown() async {
    final process = _process;
    final client = _client;
    _process = null;
    _client = null;
    final channel = _channel;
    _channel = null;
    // The process is intentionally going away: a subsequent exit must not be
    // reported as an unexpected core failure.  The exit listener checks
    // identity against _process, which is already null.
    if (client != null) {
      try {
        await client.stop(Empty()).timeout(const Duration(milliseconds: 1500));
      } catch (_) {
        // The engine is about to be stopped by closing stdin anyway.
      }
    }
    if (process != null) {
      try {
        await process.stdin.close().timeout(const Duration(seconds: 1));
      } catch (_) {}
      try {
        await process.exitCode.timeout(const Duration(seconds: 3));
      } catch (_) {
        try {
          process.kill(ProcessSignal.sigkill);
        } catch (_) {}
        try {
          await process.exitCode.timeout(const Duration(seconds: 2));
        } catch (_) {}
      }
    }
    if (channel != null) {
      try {
        await channel.shutdown().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
  }

  void _addLog(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    _recentLogs.add(trimmed);
    if (_recentLogs.length > 200) _recentLogs.removeAt(0);
  }

  static String _randomSecret() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  static String? _decodeProfileTitle(String value) {
    final input = value.trim();
    if (input.isEmpty) return null;
    if (input.startsWith('base64:')) {
      try {
        return utf8
            .decode(base64.decode(base64.normalize(input.substring(7))))
            .trim();
      } catch (_) {
        return null;
      }
    }
    return input;
  }
}

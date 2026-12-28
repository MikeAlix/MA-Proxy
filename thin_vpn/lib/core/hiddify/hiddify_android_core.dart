import 'dart:async';
import 'dart:io';

import 'package:grpc/grpc.dart';

import '../../android/android_bridge.dart';
import '../../app_paths.dart';
import '../../hiddify/generated/v2/hcommon/common.pb.dart';
import '../../hiddify/generated/v2/hcore/hcore_service.pbgrpc.dart';
import '../../l10n.dart';
import '../../models.dart';
import '../core_contract.dart';
import 'hiddify_desktop_core.dart';

/// Android Hiddify-core implementation of [AndroidCoreBackend].
///
/// Differences from the Windows engine:
///  - there is no `MAProxyCore.exe`; the Hiddify core runs **in the app process**
///    (`Mobile.setup`, SetupMode 3, `MaPlatform`), started/stopped through
///    [AndroidBridge]. One in-process gRPC server on `127.0.0.1:<free port>` serves
///    everything: parse, fetchUrl, changeHiddifySettings, start/stop, core info,
///    groups, system info, selectOutbound, urlTest;
///  - [start] first starts the foreground `MaVpnService` (VPN consent + persistent
///    notification + per-app allowlist) and then sends the start request; the core
///    opens the TUN through `MaPlatform` -> `MaVpnService.openTun`, so `configContent`
///    is passed exactly as on Windows (`StartRequest(configContent: ..., configName: ...)`);
///  - [shutdown] fully stops the VPN and the core (gRPC stop -> stopVpn -> `Mobile.close(3)`),
///    matching the controller's "fresh core for every connection" rule;
///  - [onExit] fires when the core reports that it stopped by itself
///    (`Mobile.setCoreStoppedListener` -> event `coreStopped`), so the controller's
///    automatic recovery runs; a VPN revoke / notification Disconnect is delivered as
///    `vpnStopped` and handled by the Android entrypoint (`controller.disconnect()`).
class HiddifyAndroidCore extends HiddifyDesktopCore
    implements AndroidCoreBackend {
  HiddifyAndroidCore(AppPaths paths, {L Function()? l10n})
    : _l10n = l10n,
      super(paths, l10n: l10n);

  final L Function()? _l10n;
  L get _l => _l10n?.call() ?? const L(AppLanguage.ru);

  ClientChannel? _androidChannel;
  CoreClient? _androidClient;
  Future<CoreClient>? _androidStarting;
  StreamSubscription<Map<String, dynamic>>? _eventSub;
  final StreamController<void> _exitController =
      StreamController<void>.broadcast();
  final List<String> _logs = [];
  bool _vpnRunning = false;
  bool _exited = false;

  // Per-app allowlist + notification language, set by [configureAndroid].
  bool _perAppEnabled = false;
  String _perAppMode = 'include';
  List<String> _perAppPackages = const [];
  String _language = 'ru';

  // ------------------------------------------------------------------ CoreEngine API

  @override
  Stream<void> get onExit => _exitController.stream;

  @override
  List<String> get recentLogs => List.unmodifiable(_logs);

  @override
  bool get isStarted => _androidClient != null;

  @override
  bool get hasProcess => _androidClient != null;

  @override
  File get engineFile => File('${paths.dataDir.path}/android-core-inprocess');

  /// Stores the per-app allowlist and language for the next [start] (also updates the
  /// native prefs immediately so a notification already showing picks up the language).
  Future<void> configureAndroid({
    required bool perAppEnabled,
    required String perAppMode,
    required List<String> perAppPackages,
    required String language,
  }) async {
    _perAppEnabled = perAppEnabled && perAppPackages.isNotEmpty;
    _perAppMode = perAppMode == 'exclude' ? 'exclude' : 'include';
    _perAppPackages = List<String>.unmodifiable(perAppPackages);
    _language = language == 'en' ? 'en' : 'ru';
    if (_androidClient != null) {
      try {
        await AndroidBridge.setPerApp(
          enabled: _perAppEnabled,
          mode: _perAppMode,
          packages: _perAppPackages,
        );
      } catch (_) {
        // Not fatal: startVpn writes the prefs again before opening the TUN.
      }
    }
  }

  @override
  Future<CoreClient> ensureStarted() {
    final existing = _androidClient;
    if (existing != null) return Future.value(existing);
    final starting = _androidStarting;
    if (starting != null) return starting;
    final future = _startAndroid();
    _androidStarting = future;
    return future.whenComplete(() {
      if (identical(_androidStarting, future)) _androidStarting = null;
    });
  }

  /// Re-attaches to the already running in-process core / VPN when the Flutter
  /// engine was recreated (for example the activity was destroyed while the
  /// foreground service kept the VPN alive).  Returns false when no live
  /// tunnel/core is available, in which case a fresh start is required.
  Future<bool> attachIfRunning() async {
    if (_androidClient != null) return true;
    ClientChannel? channel;
    try {
      if (!await AndroidBridge.isVpnRunning()) return false;
      final port = await AndroidBridge.getGrpcPort();
      if (port <= 0) return false;
      channel = ClientChannel(
        '127.0.0.1',
        port: port,
        options: const ChannelOptions(
          credentials: ChannelCredentials.insecure(),
          connectionTimeout: Duration(seconds: 5),
        ),
      );
      final client = CoreClient(channel);
      await client.getSystemInfo(Empty()).timeout(const Duration(seconds: 6));
      // The UI session has proven it can talk to the running core: release the
      // headless always-on session that originally brought it up (if any).
      await AndroidBridge.claimForegroundSession();
      _androidChannel = channel;
      _androidClient = client;
      _vpnRunning = true;
      _exited = false;
      _ensureEventSub();
      _addLog('adopted running core on 127.0.0.1:$port');
      return true;
    } catch (e) {
      _addLog('attach to running core failed: $e');
      try {
        await channel?.shutdown();
      } catch (_) {}
      return false;
    }
  }

  Future<CoreClient> _startAndroid() async {
    _ensureEventSub();
    // Do NOT stop an already-running service here: when Android's Always-on VPN
    // starts MaVpnService on its own, the headless session must reuse that
    // foreground service (startVpn() below accepts it as already running and
    // the fresh core opens its TUN).  Orphaned UI tunnels are handled in
    // _runAndroid() (adopt or clean up) before connect() is ever called.
    final dirs = paths;
    var port = 0;
    try {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      port = socket.port;
      await socket.close();
    } catch (_) {
      port = 17078;
    }
    try {
      await AndroidBridge.setup(
        baseDir: dirs.coreBaseDir,
        workingDir: dirs.coreBaseDir,
        tempDir: dirs.coreTempDir,
        grpcPort: port,
      );
    } on AndroidBridgeException catch (e) {
      _addLog('core setup failed: ${e.code} ${e.message}');
      throw CoreException(
        _l.errorCoreNotStarted,
        e.message.isEmpty ? e.code : e.message,
      );
    } catch (e) {
      _addLog('core setup failed: $e');
      throw CoreException(_l.errorCoreNotStarted, '$e');
    }

    final channel = ClientChannel(
      '127.0.0.1',
      port: port,
      options: const ChannelOptions(
        credentials: ChannelCredentials.insecure(),
        connectionTimeout: Duration(seconds: 5),
      ),
    );
    final client = CoreClient(channel);
    try {
      // Verify the in-process gRPC server really answers before exposing the client.
      await client.getSystemInfo(Empty()).timeout(const Duration(seconds: 10));
    } catch (error) {
      _addLog('core gRPC not ready: $error');
      try {
        await channel.shutdown();
      } catch (_) {}
      try {
        await AndroidBridge.closeCore();
      } catch (_) {}
      throw CoreException(_l.errorCoreStart, '$error');
    }
    _androidChannel = channel;
    _androidClient = client;
    _exited = false;
    _addLog('in-process core ready on 127.0.0.1:$port');
    return client;
  }

  @override
  Future<CoreStartResult> start(List<VpnProfile> profiles, String name) async {
    await client;
    if (!_vpnRunning) {
      try {
        final started = await AndroidBridge.startVpn(
          perAppEnabled: _perAppEnabled,
          perAppMode: _perAppMode,
          perAppPackages: _perAppPackages,
          language: _language,
        );
        if (!started) {
          throw CoreException(_vpnErrorText('vpn_permission_denied'));
        }
      } on AndroidBridgeException catch (e) {
        _addLog('startVpn failed: ${e.code} ${e.message}');
        throw CoreException(_vpnErrorText(e.code));
      }
      _vpnRunning = true;
    }
    return super.start(profiles, name);
  }

  @override
  Future<bool> ping({Duration timeout = const Duration(seconds: 6)}) async {
    final c = _androidClient;
    if (c == null) return false;
    try {
      await c.getSystemInfo(Empty()).timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Fully stops the connection: gRPC stop (core closes its TUN), stop the foreground
  /// service (releases the fd), close the core and its gRPC server, drop the channel.
  /// Safe to call repeatedly and at any time.
  @override
  Future<void> shutdown() async {
    final c = _androidClient;
    final channel = _androidChannel;
    _androidClient = null;
    _androidChannel = null;
    _vpnRunning = false;
    if (c != null) {
      try {
        await c.stop(Empty()).timeout(const Duration(milliseconds: 1500));
      } catch (_) {
        // Core may already be stopped or wedged; closeCore stops it anyway.
      }
    }
    try {
      await AndroidBridge.stopVpn().timeout(const Duration(seconds: 6));
    } catch (_) {}
    try {
      await AndroidBridge.closeCore().timeout(const Duration(seconds: 9));
    } catch (_) {}
    if (channel != null) {
      try {
        await channel.shutdown().timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    _addLog('engine shut down');
  }

  // ------------------------------------------------------------------ native events

  void _ensureEventSub() {
    if (_eventSub != null) return;
    try {
      _eventSub = AndroidBridge.events.listen(
        _onAndroidEvent,
        onError: (Object _, StackTrace __) {},
      );
    } catch (_) {
      // Channel not available (e.g. unit test); events are optional.
    }
  }

  void _onAndroidEvent(Map<String, dynamic> event) {
    final type = event['event']?.toString();
    if (type == 'coreStopped') {
      final message = event['message']?.toString() ?? '';
      _addLog('core stopped by itself: $message');
      _fireExit();
    }
    // `vpnStopped` (notification Disconnect / system revoke) is handled by the app
    // entrypoint, which calls controller.disconnect() so the UI settles cleanly.
  }

  void _fireExit() {
    if (_exited) return;
    _exited = true;
    _exitController.add(null);
  }

  void _addLog(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return;
    _logs.add(trimmed);
    if (_logs.length > 200) _logs.removeAt(0);
  }

  String _vpnErrorText(String code) {
    final ru = _language != 'en';
    switch (code) {
      case 'vpn_permission_denied':
        return ru
            ? 'Нужно разрешить подключение VPN в системном диалоге'
            : 'Allow the VPN connection in the system dialog';
      case 'vpn_timeout':
        return ru
            ? 'Диалог разрешения VPN не был подтверждён'
            : 'The VPN permission dialog was not answered';
      case 'vpn_cancelled':
        return ru
            ? 'Подключение VPN отменено'
            : 'The VPN connection was cancelled';
      case 'notifications_denied':
        return ru
            ? 'Разрешите уведомления MA Proxy — без них realme/Android может останавливать VPN в фоне'
            : 'Allow MA Proxy notifications — without them realme/Android may stop the VPN in the background';
      case 'no_activity':
        return ru
            ? 'Откройте MA Proxy и повторите подключение'
            : 'Open MA Proxy and try connecting again';
      case 'vpn_service_start':
      case 'vpn_service':
        return ru
            ? 'Не удалось запустить VPN-сервис'
            : 'Could not start the VPN service';
      default:
        return ru ? 'Не удалось запустить VPN' : 'Could not start the VPN';
    }
  }
}

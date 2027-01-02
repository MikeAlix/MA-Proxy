import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'android/android_bridge.dart';
import 'app_paths.dart';
import 'app_version.dart';
import 'auto_select_policy.dart';
import 'core/core_contract.dart';
import 'core/core_factory.dart';
import 'settings.dart';
import 'l10n.dart';
import 'models.dart';
import 'profile_store.dart';
import 'startup_policy.dart';
import 'update_checker.dart';
import 'windows_autostart.dart';
import 'windows_elevation.dart';

enum VpnStatus { disconnected, connecting, connected, disconnecting, error }

class _StartWaiter {
  _StartWaiter(this.l);

  final L l;
  final completer = Completer<void>();
  bool starting = false;
  bool done = false;

  void onStatus(CoreStatus status) {
    if (done) return;
    switch (status.coreState) {
      case CoreState.starting:
        starting = true;
      case CoreState.started:
      case CoreState.waiting:
      case CoreState.noAvailableProxies:
      case CoreState.hotReloading:
        _completeSuccess();
      case CoreState.stopped:
        if (starting) {
          _completeError(
            CoreException(
              l.errorConnectFailed,
              status.message.isEmpty ? null : status.message,
            ),
          );
        }
      case CoreState.stopping:
        break;
      default:
        break;
    }
  }

  void _completeSuccess() {
    if (done) return;
    done = true;
    completer.complete();
  }

  void _completeError(Object error) {
    if (done) return;
    done = true;
    completer.completeError(error);
  }

  void fail(CoreException error) {
    if (!done) _completeError(error);
  }
}

class AppController extends ChangeNotifier {
  AppController(
    this.paths, {
    this.headlessSession = false,
    CoreBackend? coreBackend,
  }) : store = ProfileStore(paths.profilesFile) {
    // The controller knows only CoreBackend.  The factory is the single place
    // that chooses an engine adapter (and a test can inject a fake).
    final locale = () => L(languageFromCode(settings.language));
    engine = coreBackend ?? createCoreBackend(paths, l10n: locale);
  }

  final AppPaths paths;

  /// True for the headless Always-on VPN session started by the system (no UI).
  /// Such a session must never tear down a working tunnel just because an
  /// auto-update changed server nodes: restarting a foreground service from
  /// the background is restricted on Android 12+, so the new nodes simply
  /// apply on the next normal reconnect.
  final bool headlessSession;
  late final CoreBackend engine;
  final ProfileStore store;

  /// Whether MA Proxy runs on Android (native VPN service, package allowlist,
  /// battery exemption, no tray/autostart/window management).
  bool get isAndroid => Platform.isAndroid;

  AppSettings settings = AppSettings();
  VpnStatus status = VpnStatus.disconnected;
  CoreState coreState = CoreState.stopped;
  CoreState _previousCoreState = CoreState.stopped;
  String? lastError;
  String? autostartError;

  List<VpnNode> nodes = [];
  final Map<String, VpnNode> _nodeByTag = {};
  final Map<String, int> _delays = {};
  final Map<String, String> _typeLabels = {};
  CoreAutoGroup? _autoGroup;

  bool autoMode = true;
  String? manualNodeTag;
  bool noAvailableProxies = false;

  /// Traffic snapshot shown in the UI.  Updated every two seconds (and once
  /// shortly after connecting) together with [downlinkSpeed] and
  /// [uplinkSpeed], so the numbers are fresh but still calm.
  CoreTrafficInfo? systemInfo;

  /// Smoothed channel speed in bytes per second (exponential average of the
  /// last 2-second core byte-counter deltas).
  int downlinkSpeed = 0;
  int uplinkSpeed = 0;

  /// Android background-reliability state (always "ready" on other platforms).
  bool androidBatteryExempt = true;
  bool androidNotificationsEnabled = true;

  /// Android system Always-on VPN: the OS can (re)start MA Proxy's service;
  /// the app starts a headless session and connects automatically.
  bool androidAlwaysOnVpn = false;
  bool get androidBackgroundReady =>
      !Platform.isAndroid ||
      (androidBatteryExempt && androidNotificationsEnabled);
  static const _trafficInterval = Duration(seconds: 2);
  static const _trafficFirstSnapshotDelay = Duration(milliseconds: 1200);
  bool isTestingPings = false;
  bool _autoUpdateRunning = false;
  DateTime? _lastAutoUpdateCheckAt;
  String? _autoUpdateError;
  bool updateCheckRunning = false;
  UpdateInfo? availableUpdate;
  String? updateCheckError;
  bool backgroundCheckRunning = false;
  Timer? _autoUpdateRetryTimer;
  int _autoUpdateFailures = 0;
  DateTime? _nextAutoUpdateRetryAt;
  bool _healthCheckRunning = false;
  bool _nodeHealthProbeRunning = false;
  DateTime? _lastNodeHealthProbeAt;
  DateTime? _lastAutoSwitchAt;
  bool _recovering = false;
  bool _recoveryScheduled = false;
  /// True while the app itself should restore a dropped tunnel: set after a
  /// successful connect, cleared only by an explicit disconnect.  Drives the
  /// app-level auto-reconnect without relying on Android Always-on VPN.
  bool _autoReconnect = false;
  Timer? _reconnectRetryTimer;
  CoreTrafficInfo? _latestSystemInfo;
  int? _snapshotDown;
  int? _snapshotUp;
  DateTime? _snapshotAt;
  bool _settingsDirty = true;
  bool _initialized = false;

  StreamSubscription<CoreStatus>? _statusSub;
  StreamSubscription<CoreAutoGroup>? _autoGroupSub;
  StreamSubscription<CoreTrafficInfo>? _systemSub;
  final List<_StartWaiter> _startWaiters = [];
  Future<void> _lifecycle = Future<void>.value();
  Timer? _trafficTimer;
  Timer? _trafficFirstTimer;
  Timer? _watchdogTimer;
  Timer? _pingStateTimer;
  Timer? _autoUpdateTimer;
  Timer? _autoUpdateStartupTimer;
  Timer? _updateCheckStartupTimer;
  Timer? _backgroundCheckStartupTimer;
  Timer? _backgroundCheckTimer;
  Timer? _idleShutdownTimer;
  Timer? _autoUpdateImmediateTimer;
  Timer? _autoBestTimer;
  String? _autoSelectedTag;
  bool _autoSelectInFlight = false;
  final Map<String, int> _downloadSpeeds = {};
  final Map<String, DateTime> _downloadSpeedAt = {};
  final Set<String> _speedTestInFlight = {};
  Timer? _qualityTimer;
  Timer? _qualityProbeUiTimer;
  bool qualityProbeRunning = false;
  DateTime? _lastQualityRoundAt;
  DateTime? _qualityWaitStartedAt;
  Timer? _subscriptionRecheckTimer;
  DateTime? _forceBestRecheckUntil;
  String _networkType = 'other';
  StreamSubscription<Map<String, dynamic>>? _networkEventsSub;
  Timer? _networkRecheckTimer;

  bool get _isOffline => Platform.isAndroid && _networkType == 'none';

  L get _l => L(languageFromCode(settings.language));

  // -------------------------------------------------------------------------
  // Subscription auto-update visibility

  /// True while a periodic or manual URL-subscription refresh is running.
  bool get autoUpdateRunning => _autoUpdateRunning;

  /// When the last auto/manual check finished in this session (null before).
  DateTime? get lastAutoUpdateCheckAt => _lastAutoUpdateCheckAt;
  DateTime? get nextAutoUpdateRetryAt => _nextAutoUpdateRetryAt;

  /// Message of the last failed URL refresh (null when the last check was
  /// clean or did not run).
  String? get autoUpdateError => _autoUpdateError;

  bool get hasUrlSubscriptions =>
      store.profiles.any((profile) => (profile.url?.trim() ?? '').isNotEmpty);

  /// Persisted `updatedAt` of the most recently refreshed URL subscription
  /// (survives restarts, so Settings can show "обновлено 05:23").
  DateTime? get lastSubscriptionUpdateAt {
    DateTime? latest;
    for (final profile in store.profiles) {
      if ((profile.url?.trim() ?? '').isEmpty) continue;
      final at = profile.updatedAt;
      if (at != null && (latest == null || at.isAfter(latest))) {
        latest = at;
      }
    }
    return latest;
  }

  /// Manual "Проверить сейчас": refresh every URL subscription, even if its
  /// interval has not elapsed yet.
  Future<void> checkSubscriptionsNow() async {
    if (_autoUpdateRunning || isBusy || _recovering) return;
    await _autoUpdateTick(checkStale: false);
  }

  /// Serializes connect/disconnect/recovery/settings-reconnect work so two
  /// lifecycle operations can never fight over the core process.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _lifecycle = _lifecycle.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadSettings();
    autoMode = settings.autoSelect;
    await store.load();
    _rebuildNodes();
    engine.onExit.listen((_) => _onEngineExit());
    if (Platform.isAndroid) {
      _networkEventsSub ??= AndroidBridge.events.listen(_onAndroidBridgeEvent);
      unawaited(refreshAndroidNetworkType());
    }
    // The environment hook lets integration checks drive the controller
    // without touching the real scheduled task.
    if (Platform.environment['MA_PROXY_NO_AUTOSTART'] != '1') {
      unawaited(_applyAutostart());
    }
    _restartAutoUpdateTimer();
    _autoUpdateStartupTimer = Timer(const Duration(seconds: 6), () {
      if (settings.autoUpdateMinutes > 0) {
        unawaited(_autoUpdateTick(checkStale: true));
      }
    });
    if (!headlessSession) {
      _updateCheckStartupTimer = Timer(const Duration(seconds: 10), () {
        unawaited(_maybeAutoCheckForUpdates());
      });
    }
    if (Platform.isAndroid) {
      await refreshAndroidPermissions();
      if (!headlessSession) {
        _backgroundCheckStartupTimer = Timer(const Duration(seconds: 15), () {
          unawaited(_maybeDailyBackgroundCheck());
        });
        _backgroundCheckTimer = Timer.periodic(const Duration(hours: 6), (_) {
          unawaited(_maybeDailyBackgroundCheck());
        });
      }
    }
    notifyListeners();
  }

  /// Weekly background check of the public GitHub release. Private builds use
  /// the same check only as a notification to update the private build by hand.
  Future<void> _maybeAutoCheckForUpdates() async {
    if (headlessSession) return;
    final last = settings.lastUpdateCheckAt;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (last != null && now - last < kUpdateCheckInterval.inMilliseconds) {
      return;
    }
    if (isBusy) {
      _updateCheckStartupTimer?.cancel();
      _updateCheckStartupTimer = Timer(const Duration(seconds: 60), () {
        unawaited(_maybeAutoCheckForUpdates());
      });
      return;
    }
    await checkForUpdates(manual: false);
  }

  Future<void> checkForUpdates({bool manual = false}) async {
    if (updateCheckRunning) return;
    updateCheckRunning = true;
    if (manual) updateCheckError = null;
    notifyListeners();
    try {
      await _ensureEngine();
      var privateUpdateResolved = false;
      if (kIsPrivateBuild) {
        try {
          final manifest = await engine.fetchSubscription(
            kPrivateUpdateManifestUrl,
          );
          final privateInfo = parsePrivateManifest(
            manifest.content,
            android: Platform.isAndroid,
          );
          if (privateInfo != null &&
              isNewerUpdate(
                latestVersion: privateInfo.version,
                latestBuild: privateInfo.build,
                currentVersion: kAppVersion,
                currentBuild: kAppBuild,
              )) {
            availableUpdate = privateInfo;
            updateCheckError = null;
            settings.lastUpdateCheckAt = DateTime.now().millisecondsSinceEpoch;
            await _saveSettings();
            privateUpdateResolved = true;
          }
        } catch (_) {
          // Private manifest unavailable: fall back to the public GitHub
          // notification so the user still learns about a newer release.
        }
      }
      if (!privateUpdateResolved) {
        final fetched = await engine.fetchSubscription(kLatestReleaseApiUrl);
        final info = parseLatestRelease(fetched.content);
        if (info == null) {
          throw CoreException(_l.errorUpdateCheckFailed);
        }
        availableUpdate = isNewerVersion(info.version, kAppVersion)
            ? info
            : null;
        updateCheckError = null;
        settings.lastUpdateCheckAt = DateTime.now().millisecondsSinceEpoch;
        await _saveSettings();
      }
    } catch (error) {
      updateCheckError =
          error is CoreException ? error.toString() : _l.errorUpdateCheckFailed;
    } finally {
      updateCheckRunning = false;
      _scheduleIdleCoreShutdown();
      notifyListeners();
    }
  }

  void _onAndroidBridgeEvent(Map<String, dynamic> event) {
    if (event['event'] == 'networkChanged') {
      _setNetworkType(event['transport']?.toString() ?? 'other');
    }
  }

  Future<void> refreshAndroidNetworkType() async {
    if (!Platform.isAndroid) return;
    try {
      final type = await AndroidBridge.getNetworkType();
      if (type.isNotEmpty) _setNetworkType(type);
    } catch (_) {
      // Network-type detection is best-effort; selection still works.
    }
  }

  void _setNetworkType(String transport) {
    final next = transport.trim().isEmpty ? 'other' : transport.trim();
    if (next == _networkType) return;
    _networkType = next;
    // A speed measured on the previous network is not evidence for the new
    // one. URL tests also need to run immediately after a handover.
    _downloadSpeeds.clear();
    _downloadSpeedAt.clear();
    _speedTestInFlight.clear();
    _lastQualityRoundAt = null;
    notifyListeners();
    if (status == VpnStatus.connected) {
      // The handover callback often arrives before the new network is usable.
      // An immediate URL test then fails for every node and leaves all pings
      // empty until the next regular interval. Retry after the network settles.
      _scheduleNetworkRecheck();
      return;
    }
    // The tunnel is being restored and a network (Wi-Fi / cellular) just came
    // back: do not wait for the retry timer, try immediately.
    if (_autoReconnect && next != 'none' && _reconnectRetryTimer != null) {
      _reconnectRetryTimer!.cancel();
      _reconnectRetryTimer = null;
      _scheduleRecovery(_l.errorCoreLost);
    }
  }

  void _scheduleNetworkRecheck({
    Duration delay = const Duration(milliseconds: 1200),
  }) {
    if (!Platform.isAndroid || status != VpnStatus.connected) return;
    _networkRecheckTimer?.cancel();
    _networkRecheckTimer = Timer(delay, () {
      _networkRecheckTimer = null;
      unawaited(_runNetworkRecheck(0));
    });
  }

  Future<void> _runNetworkRecheck(int attempt) async {
    if (!Platform.isAndroid || status != VpnStatus.connected) return;
    final tags = [for (final node in nodes) node.internalTag];
    if (tags.isEmpty) return;
    try {
      await engine.requestUrlTest(tags);
    } catch (_) {
      // The next attempt (or the regular URL test) retries.
    }
    if (status != VpnStatus.connected) return;
    if (settings.autoSelect && autoMode) {
      _scheduleAutoBestSelection(delay: const Duration(milliseconds: 650));
      _scheduleQualityRound(delay: const Duration(seconds: 3));
    }
    if (attempt < 2) {
      _networkRecheckTimer?.cancel();
      _networkRecheckTimer = Timer(
        Duration(seconds: attempt == 0 ? 3 : 6),
        () {
          _networkRecheckTimer = null;
          unawaited(_runNetworkRecheck(attempt + 1));
        },
      );
    }
  }

  Future<void> _loadSettings() async {
    if (!await paths.settingsFile.exists()) return;
    try {
      final decoded = jsonDecode(await paths.settingsFile.readAsString());
      if (decoded is Map) {
        settings = AppSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      settings = AppSettings();
    }
  }

  Future<void> _saveSettings() async {
    await paths.settingsFile.parent.create(recursive: true);
    await paths.settingsFile.writeAsString(
      jsonEncode(settings.toJson()),
      flush: true,
    );
  }

  Future<void> _applyAutostart() async {
    final l = _l;
    if (Platform.isAndroid) {
      // No boot receiver/autostart on Android in this build: the VPN service is
      // started when the user connects, and the foreground service + battery
      // exemption keep it alive in the background. Never touch Windows autostart.
      autostartError = null;
      return;
    }
    if (!WindowsElevation.hasSufficientIntegrity()) {
      // A processed launched with a restricted token (for example from a
      // sandboxed folder) cannot open TUN nor write the autostart task.  Ask
      // Windows to run the task command elevated would point autostart at that
      // restricted copy, so just explain the situation instead.
      autostartError = l.autostartAccessDenied;
      notifyListeners();
      return;
    }
    try {
      final ok = await WindowsAutostart.apply(
        settings.autoStart,
        Platform.resolvedExecutable,
      );
      final detail = WindowsAutostart.lastError;
      if (ok) {
        autostartError = null;
      } else if (WindowsAutostart.lastFailure ==
          AutostartFailure.accessDenied) {
        autostartError = l.autostartAccessDenied;
      } else if (detail == null || detail.isEmpty) {
        autostartError = l.autostartFailed;
      } else {
        autostartError = l.autostartFailedWithDetail(detail);
      }
      notifyListeners();
    } catch (error) {
      autostartError = l.autostartErrorWith('$error');
      notifyListeners();
    }
  }

  List<VpnProfile> get activeProfiles =>
      store.profiles.where((profile) => profile.active).toList();

  List<String> get protocols {
    final set = <String>{};
    for (final node in nodes) {
      set.add(node.protocol);
    }
    final list = set.toList()..sort();
    return list;
  }

  bool get isConnected => status == VpnStatus.connected;
  bool get isBusy =>
      status == VpnStatus.connecting || status == VpnStatus.disconnecting;
  String get networkType => _networkType;
  bool get isCellularNetwork =>
      Platform.isAndroid && _networkType == 'cellular';
  bool get mobileProfileActive =>
      Platform.isAndroid && settings.mobileProfile && isCellularNetwork;
  int? downloadSpeedFor(String tag) {
    final at = _downloadSpeedAt[tag];
    if (at == null || DateTime.now().difference(at) > _speedFreshness) {
      return null;
    }
    return _downloadSpeeds[tag];
  }
  DateTime? get lastQualityRoundAt => _lastQualityRoundAt;
  Set<String> get _udpOnlyNodeTags => {
    for (final node in nodes)
      if (isUdpOnlyNode(
        type: node.type,
        name: node.name,
        transport: node.transport,
      ))
        node.internalTag,
  };
  Set<String> _autoEligibleTags() => _nodeByTag.keys.toSet();
  Set<String> get _sshNodeTags => {
    for (final node in nodes)
      if (node.type.toLowerCase() == 'ssh') node.internalTag,
  };

  VpnNode? get automaticBestNode => _nodeByTag[_autoBestTag()];
  VpnNode? get manualNode => _nodeByTag[manualNodeTag];
  VpnNode? get displayedNode => autoMode ? automaticBestNode : manualNode;
  String? _autoBestTag() {
    final chosen = _autoSelectedTag;
    if (chosen != null && _nodeByTag.containsKey(chosen)) return chosen;
    // The adapter resolves Hiddify's `lowest`/`balance`/`select` fallbacks into
    // one neutral selectedTag; no Hiddify group names live in this file.
    final selected = _autoGroup?.selectedTag;
    return selected == null || selected.isEmpty ? null : selected;
  }

  int? delayFor(String tag) {
    final value = _delays[tag];
    if (value == null || value <= 0 || value >= 60000) return null;
    return value;
  }

  String? typeLabelFor(String tag) => _typeLabels[tag];

  Future<void> _ensureEngine() async {
    await engine.ensureStarted();
    if (_statusSub == null) {
      _statusSub = engine.watchCoreInfo().listen(
        _onCoreInfo,
        onError: (Object error, StackTrace stack) =>
            _onStatusStreamError(error),
        cancelOnError: false,
      );
    }
  }

  void _onStatusStreamError(Object error) {
    if (status == VpnStatus.connected) {
      _scheduleRecovery(_l.errorCoreLost);
    } else if (status == VpnStatus.connecting) {
      _failStartWaiters(CoreException(_l.errorCoreLost, '$error'));
    }
  }

  void _failStartWaiters(CoreException error) {
    for (final waiter in List.of(_startWaiters)) {
      waiter.fail(error);
    }
  }

  Future<void> _ensureSettingsApplied() async {
    if (!_settingsDirty) return;
    final current = engine;
    if (current is AndroidCoreBackend) {
      // Per-app allowlist (packages) + notification language go to the native
      // bridge; the core JSON below carries the region/DNS policy only.
      await current.configureAndroid(
        perAppEnabled: settings.perAppEnabled,
        perAppMode: 'include',
        perAppPackages: settings.perAppPackages,
        language: settings.language,
      );
    }
    await engine.applySettings(settings);
    _settingsDirty = false;
  }

  Future<void> _startAndWait(List<VpnProfile> profiles, String name) async {
    final waiter = _StartWaiter(_l);
    _startWaiters.add(waiter);
    try {
      final response = await engine.start(profiles, name);
      if (!response.accepted) {
        throw CoreException(
          _l.errorStartVpn,
          response.message.isEmpty ? _l.errorConnectFailed : response.message,
        );
      }
      if (!waiter.done && _isRunningState(coreState)) {
        waiter._completeSuccess();
      }
      await waiter.completer.future.timeout(const Duration(seconds: 45));
    } finally {
      _startWaiters.remove(waiter);
    }
  }

  bool _isRunningState(CoreState state) =>
      state == CoreState.started ||
      state == CoreState.waiting ||
      state == CoreState.noAvailableProxies ||
      state == CoreState.hotReloading;

  Future<void> connect() => _enqueue(() => _connect());

  /// Connects automatically after Windows logon when the app was started by
  /// its autostart task.  Manual launches never call this method.
  Future<void> autoConnectAfterWindowsLogon() async {
    bool eligible() => shouldAutoConnectAtWindowsStartup(
      launchedByAutostart: true,
      isWindows: Platform.isWindows,
      autoStartEnabled: settings.autoStart,
      activeProfiles: activeProfiles,
    );
    if (!eligible()) return;
    // Let the tray, window manager and network stack settle after logon.
    await Future<void>.delayed(const Duration(seconds: 2));
    // Re-check: the user may have changed settings or already connected.
    if (!eligible() || status != VpnStatus.disconnected) return;
    try {
      await connect();
    } catch (_) {
      // _connect records lastError and sets VpnStatus.error.  Keep the tray
      // app alive so the user can inspect the error and retry from the UI.
    }
  }

  Future<void> _connect({bool force = false}) async {
    if (!force &&
        (status == VpnStatus.connected || status == VpnStatus.connecting)) {
      return;
    }
    if (activeProfiles.isEmpty) {
      status = VpnStatus.disconnected;
      notifyListeners();
      throw CoreException(_l.errorNoActiveProfiles);
    }
    final active = activeProfiles;
    final hasNodes = active.any(
      (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
    );
    if (!hasNodes) {
      status = VpnStatus.disconnected;
      notifyListeners();
      throw CoreException(_l.errorNoServersInActive);
    }
    status = VpnStatus.connecting;
    lastError = null;
    noAvailableProxies = false;
    _resetAutoSelectionState();
    _clearTraffic();
    notifyListeners();
    try {
      // A previous attempt, an interrupted stop or an orphaned core must
      // never be reused: every connection starts with a fresh core process.
      // This prevents "the core can be started only once it is stopped" and
      // removes any stale TUN left behind by a failed attempt.
      if (engine.hasProcess || engine.isStarted) {
        await _shutdownCore();
        status = VpnStatus.connecting;
        notifyListeners();
      }
      await _ensureEngine();
      await _ensureSettingsApplied();
      final name = active.length == 1 ? active.first.name : _l.allSubscriptions;
      await _startAndWait(active, name);
      if (status == VpnStatus.error) {
        throw CoreException(lastError ?? _l.errorConnectFailed);
      }
      status = VpnStatus.connected;
      _autoReconnect = true;
      _reconnectRetryTimer?.cancel();
      _reconnectRetryTimer = null;
      _ensureRuntimeListeners();
      await _applyInitialSelection();
      _startTrafficTimer();
      _startWatchdog();
      if (Platform.isAndroid) {
        unawaited(AndroidBridge.setDesiredConnected(true));
      }
      notifyListeners();
    } catch (error) {
      final exception = error is CoreException
          ? error
          : CoreException(_l.errorConnectFailed, '$error');
      // Tear the core down on every failed start: leaving it running would
      // keep TUN up while the UI says "error", blackholing traffic and
      // making the next start fail with "core can be started only once...".
      await _shutdownCore();
      status = VpnStatus.error;
      lastError = _isPrivilegeError(exception.detail)
          ? _l.errorNeedAdmin
          : exception.message +
                (exception.detail == null || exception.detail!.isEmpty
                    ? ''
                    : ': ${exception.detail}');
      noAvailableProxies = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<void> disconnect() => _enqueue(_disconnectInternal);

  Future<void> _disconnectInternal() async {
    // An explicit disconnect (button, notification, system revoke) is the only
    // thing that stops app-level auto-reconnect.
    _autoReconnect = false;
    _reconnectRetryTimer?.cancel();
    _reconnectRetryTimer = null;
    if (Platform.isAndroid) {
      unawaited(AndroidBridge.setDesiredConnected(false));
    }
    if (status == VpnStatus.disconnected && !engine.hasProcess) {
      lastError = null;
      return;
    }
    if (status != VpnStatus.error) {
      status = VpnStatus.disconnecting;
      notifyListeners();
    }
    // Fully stop the core process (not just the tunnel) so TUN/routes are
    // removed reliably even when an outbound is slow to close, and so the
    // idle app does not keep the core's memory around.
    await _shutdownCore();
    status = VpnStatus.disconnected;
    lastError = null;
    notifyListeners();
  }

  /// Reads the Android permissions that decide whether the OS (especially
  /// realme UI / ColorOS) keeps the foreground VPN service alive.
  Future<void> refreshAndroidPermissions() async {
    if (!Platform.isAndroid) return;
    final battery = await AndroidBridge.isIgnoringBatteryOptimizations();
    final notifications = await AndroidBridge.areNotificationsEnabled();
    final alwaysOn = await AndroidBridge.isAlwaysOnVpnEnabled();
    if (battery == androidBatteryExempt &&
        notifications == androidNotificationsEnabled &&
        alwaysOn == androidAlwaysOnVpn) {
      return;
    }
    androidBatteryExempt = battery;
    androidNotificationsEnabled = notifications;
    androidAlwaysOnVpn = alwaysOn;
    notifyListeners();
  }

  /// Once a day check that Android still allows background work: battery
  /// optimization is off and notifications are allowed. If something is
  /// missing and notifications work, show a local system notification.
  Future<void> _maybeDailyBackgroundCheck() async {
    if (!Platform.isAndroid || headlessSession || backgroundCheckRunning) {
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final last = settings.lastBackgroundCheckAt;
    const day = Duration(hours: 24);
    if (last != null && now - last < day.inMilliseconds) return;
    backgroundCheckRunning = true;
    try {
      await refreshAndroidPermissions();
      settings.lastBackgroundCheckAt = now;
      await _saveSettings();
      final issues = <String>[];
      if (!androidBatteryExempt) {
        issues.add(
          '${_l.androidBatteryOptimization}: ${_l.androidNotAllowed}',
        );
      }
      if (!androidNotificationsEnabled) {
        issues.add(
          '${_l.androidNotifications}: ${_l.androidNotificationsDenied}',
        );
      }
      if (issues.isNotEmpty && androidNotificationsEnabled) {
        await AndroidBridge.showBackgroundCheckNotification(
          title: _l.androidBackgroundCheckTitle,
          body: _l.androidBackgroundCheckBody(issues.join('; ')),
        );
      }
    } catch (_) {
      // Best-effort: the next resume or daily tick retries.
    } finally {
      backgroundCheckRunning = false;
      notifyListeners();
    }
  }

  /// Re-attaches to a VPN/core that is still running when the Flutter engine
  /// was recreated (activity destroyed while the foreground service kept the
  /// tunnel up).  Returns true when the existing connection was adopted.
  Future<bool> tryAdoptRunningVpn() async {
    if (!Platform.isAndroid || engine is! AndroidCoreBackend) return false;
    final attached = await (engine as AndroidCoreBackend).attachIfRunning();
    if (!attached) return false;
    status = VpnStatus.connected;
    _autoReconnect = true;
    _reconnectRetryTimer?.cancel();
    _reconnectRetryTimer = null;
    lastError = null;
    noAvailableProxies = false;
    coreState = CoreState.started;
    _previousCoreState = CoreState.started;
    _clearTraffic();
    _ensureRuntimeListeners();
    _startTrafficTimer();
    _startWatchdog();
    unawaited(AndroidBridge.setDesiredConnected(true));
    notifyListeners();
    return true;
  }

  /// Called when the Android activity returns to the foreground.  Refreshes
  /// the permission banner and, if the user still wants the VPN but the OS
  /// dropped the foreground service while the app was in the background,
  /// brings it back automatically.
  Future<void> handleAndroidResume() async {
    if (!Platform.isAndroid) return;
    await refreshAndroidPermissions();
    await refreshAndroidNetworkType();
    if (status == VpnStatus.connected) _scheduleNetworkRecheck();
    unawaited(_maybeDailyBackgroundCheck());
    if (isBusy || _recovering || _recoveryScheduled) return;
    if (status != VpnStatus.disconnected) return;
    final desired = await AndroidBridge.getDesiredConnected();
    if (!desired && !androidAlwaysOnVpn) return;
    final hasNodes = activeProfiles.any(
      (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
    );
    if (!hasNodes) return;
    try {
      await connect();
    } catch (_) {
      // Keep the error state; the user can retry or check the setup banner.
    }
  }

  /// Stops the core process and clears all runtime state.  Safe to call at
  /// any time; never throws.
  Future<void> _shutdownCore() async {
    _stopWatchdog();
    _stopTrafficTimer();
    _idleShutdownTimer?.cancel();
    _idleShutdownTimer = null;
    _pingStateTimer?.cancel();
    _pingStateTimer = null;
    isTestingPings = false;
    _cancelRuntimeListeners();
    final statusSub = _statusSub;
    _statusSub = null;
    try {
      await statusSub?.cancel();
    } catch (_) {}
    try {
      await engine.shutdown();
    } catch (_) {}
    coreState = CoreState.stopped;
    _previousCoreState = CoreState.stopped;
    _settingsDirty = true;
    noAvailableProxies = false;
    systemInfo = null;
    _clearTraffic();
    _autoGroup = null;
    _delays.clear();
    _typeLabels.clear();
  }

  Future<void> toggleConnection() async {
    // Tapping while a connection attempt (or an auto-reconnect retry) is in
    // progress cancels it instead of being ignored.
    if (status == VpnStatus.disconnecting) return;
    if (status == VpnStatus.connected || status == VpnStatus.connecting) {
      await disconnect();
    } else {
      await connect();
    }
  }

  Future<void> _reconnectIfConnected() async {
    if (status == VpnStatus.connecting || status == VpnStatus.disconnecting) {
      return;
    }
    if (status == VpnStatus.error) {
      if (engine.hasProcess) {
        await _enqueue(() async {
          if (status != VpnStatus.error) return;
          await _shutdownCore();
          notifyListeners();
        });
      }
      return;
    }
    if (status != VpnStatus.connected) return;
    final shouldReconnect = activeProfiles.any(
      (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
    );
    await _enqueue(() async {
      if (status != VpnStatus.connected) return;
      await _disconnectInternal();
      if (shouldReconnect) {
        try {
          await _connect();
        } catch (_) {
          // _connect stored the error and already stopped the core.
        }
      }
    });
  }

  void _onCoreInfo(CoreStatus info) {
    final previousState = _previousCoreState;
    _previousCoreState = info.coreState;
    coreState = info.coreState;
    // Core state only drives the UI state machine while a real connection is
    // in progress.  When the core runs only to parse/fetch for an import or
    // the hourly subscription check, its STARTING/STOPPED events must not
    // flip the UI to "connecting".
    if (status == VpnStatus.connecting ||
        status == VpnStatus.connected ||
        status == VpnStatus.disconnecting) {
      switch (info.coreState) {
        case CoreState.starting:
          if (status != VpnStatus.connected &&
              status != VpnStatus.disconnecting) {
            status = VpnStatus.connecting;
          }
        case CoreState.started:
        case CoreState.waiting:
        case CoreState.noAvailableProxies:
        case CoreState.hotReloading:
          if (status != VpnStatus.connected &&
              status != VpnStatus.disconnecting) {
            status = VpnStatus.connected;
            lastError = null;
          }
          noAvailableProxies =
              info.coreState == CoreState.noAvailableProxies &&
              status == VpnStatus.connected;
          if (status == VpnStatus.connected) _ensureRuntimeListeners();
        case CoreState.stopping:
          if (status == VpnStatus.connected) {
            status = VpnStatus.connecting;
            _scheduleRecovery(_l.errorCoreStopped);
          }
        case CoreState.stopped:
          noAvailableProxies = false;
          if (status == VpnStatus.connected) {
            status = VpnStatus.connecting;
            lastError = null;
            _scheduleRecovery(_l.errorCoreStopped);
          } else if (status == VpnStatus.connecting &&
              previousState == CoreState.starting) {
            // The start waiter receives the core's message; _connect() then
            // moves to the error state and tears the core down.
          } else if (status != VpnStatus.error &&
              status != VpnStatus.connecting) {
            status = VpnStatus.disconnected;
          }
          _cancelRuntimeListeners();
        default:
          break;
      }
    }

    for (final waiter in List.of(_startWaiters)) {
      waiter.onStatus(info);
    }
    notifyListeners();
  }

  void _onEngineExit() {
    final statusSub = _statusSub;
    _statusSub = null;
    unawaited(statusSub?.cancel());
    _stopWatchdog();
    _stopTrafficTimer();
    _cancelRuntimeListeners();
    coreState = CoreState.stopped;
    _previousCoreState = CoreState.stopped;
    _settingsDirty = true;
    noAvailableProxies = false;
    systemInfo = null;
    _clearTraffic();
    _autoGroup = null;
    _delays.clear();
    _typeLabels.clear();
    final wasConnected = status == VpnStatus.connected;
    final wasConnecting = status == VpnStatus.connecting;
    if (wasConnecting) {
      _failStartWaiters(CoreException(_l.errorCoreProcessExited));
    }
    if (wasConnected) {
      // Unexpected exit (driver/network reset, sleep, external kill):
      // recover with a fresh core instead of leaving stale routes behind.
      status = VpnStatus.connecting;
      lastError = null;
      _scheduleRecovery(_l.errorCoreProcessExited);
    } else if (status != VpnStatus.error &&
        status != VpnStatus.connecting &&
        status != VpnStatus.disconnecting) {
      status = VpnStatus.disconnected;
    }
    notifyListeners();
  }

  void _ensureRuntimeListeners() {
    if (_autoGroupSub == null) {
      _autoGroupSub = engine.watchAutoGroup().listen(
        _onAutoGroup,
        onError: (Object _, StackTrace __) {},
      );
    }
    if (_systemSub == null) {
      _systemSub = engine.watchSystemInfo().listen(
        _onSystemInfo,
        onError: (Object _, StackTrace __) {},
      );
    }
  }

  /// The core reports cumulative byte counters once a second.  Every two
  /// seconds the controller turns the byte delta into a channel speed
  /// (bytes/second over the real elapsed time), eases it with an exponential
  /// average (65 % new / 35 % previous) and publishes the speed together with
  /// the exact totals.  This keeps the readout responsive and normalised to
  /// the real channel load (a 2 Mbit/s stream reads ~250 KB/s) while avoiding
  /// the per-event jitter of the raw counters.  A first snapshot 1.2 s after
  /// connecting avoids an empty card.
  void _onSystemInfo(CoreTrafficInfo info) {
    _latestSystemInfo = info;
    if (_snapshotAt == null) {
      _snapshotDown = info.downlinkTotal.toInt();
      _snapshotUp = info.uplinkTotal.toInt();
      _snapshotAt = DateTime.now();
    }
    // If the stream only starts after the first scheduled snapshot, take a
    // prompt snapshot once the baseline is available.
    if (systemInfo == null &&
        status == VpnStatus.connected &&
        _trafficTimer != null &&
        _trafficFirstTimer == null) {
      _trafficFirstTimer = Timer(const Duration(milliseconds: 700), () {
        _trafficFirstTimer = null;
        _takeTrafficSnapshot();
      });
    }
  }

  void _startTrafficTimer() {
    _stopTrafficTimer();
    _trafficFirstTimer = Timer(_trafficFirstSnapshotDelay, () {
      _trafficFirstTimer = null;
      _takeTrafficSnapshot();
    });
    _trafficTimer = Timer.periodic(
      _trafficInterval,
      (_) => _takeTrafficSnapshot(),
    );
  }

  void _stopTrafficTimer() {
    _trafficFirstTimer?.cancel();
    _trafficFirstTimer = null;
    _trafficTimer?.cancel();
    _trafficTimer = null;
  }

  void _takeTrafficSnapshot() {
    if (status != VpnStatus.connected) return;
    final info = _latestSystemInfo;
    if (info == null) return;
    final now = DateTime.now();
    final down = info.downlinkTotal.toInt();
    final up = info.uplinkTotal.toInt();
    final lastAt = _snapshotAt;
    final lastDown = _snapshotDown;
    final lastUp = _snapshotUp;
    if (lastAt != null && lastDown != null && lastUp != null) {
      final elapsedMs = now.difference(lastAt).inMilliseconds;
      if (elapsedMs >= 300) {
        final downDelta = down - lastDown;
        final upDelta = up - lastUp;
        final rawDown = (downDelta > 0 ? downDelta * 1000 / elapsedMs : 0.0);
        final rawUp = (upDelta > 0 ? upDelta * 1000 / elapsedMs : 0.0);
        if (systemInfo == null) {
          // First snapshot right after connecting: show the measured value
          // directly instead of easing up from zero.
          downlinkSpeed = rawDown.round();
          uplinkSpeed = rawUp.round();
        } else {
          downlinkSpeed = (downlinkSpeed * 0.35 + rawDown * 0.65).round();
          uplinkSpeed = (uplinkSpeed * 0.35 + rawUp * 0.65).round();
        }
      }
    }
    systemInfo = info;
    _snapshotDown = down;
    _snapshotUp = up;
    _snapshotAt = now;
    notifyListeners();
  }

  void _clearTraffic() {
    downlinkSpeed = 0;
    uplinkSpeed = 0;
    systemInfo = null;
    _latestSystemInfo = null;
    _snapshotDown = null;
    _snapshotUp = null;
    _snapshotAt = null;
  }

  void _startWatchdog() {
    _stopWatchdog();
    _watchdogTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (status == VpnStatus.connected) unawaited(_runHealthCheck());
    });
  }

  void _stopWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
  }

  Future<void> _runHealthCheck() async {
    if (_healthCheckRunning) return;
    _healthCheckRunning = true;
    try {
      if (status != VpnStatus.connected) return;
      final ok = await engine.ping(timeout: const Duration(seconds: 6));
      if (!ok && status == VpnStatus.connected) {
        _scheduleRecovery(_l.errorCoreLost);
      } else if (ok) {
        // The gRPC ping only proves that the core process is alive. Also make
        // sure the selected node still answers (manual mode included).
        unawaited(_probeCurrentNodeHealth());
      }
    } finally {
      _healthCheckRunning = false;
    }
  }

  /// While auto-select is active, periodically URL-test the currently selected
  /// node. If it stops answering, test every node and let auto-best move the
  /// connection to a working one. This catches a dead protocol between the
  /// core's normal (60–300 s) URL-test rounds.
  Future<void> _probeCurrentNodeHealth() async {
    if (_nodeHealthProbeRunning || status != VpnStatus.connected) return;
    final auto = settings.autoSelect && autoMode;
    final current = auto ? _autoSelectedTag : displayedNode?.internalTag;
    if (current == null || !_nodeByTag.containsKey(current)) return;
    final now = DateTime.now();
    final last = _lastNodeHealthProbeAt;
    if (last != null &&
        now.difference(last) < const Duration(seconds: 60)) {
      return;
    }
    _lastNodeHealthProbeAt = now;
    _nodeHealthProbeRunning = true;
    try {
      // Drop the previous result so only a fresh answer keeps the tunnel up.
      _delays.remove(current);
      await engine.requestUrlTest([current]);
      await Future<void>.delayed(const Duration(seconds: 5));
      if (status != VpnStatus.connected) return;
      final delay = _delays[current];
      if (delay != null && delay > 0 && delay < autoBestMaxDelayMs) return;
      final stillAuto = settings.autoSelect && autoMode;
      if (!auto || !stillAuto) {
        // Manual selection: the chosen node stopped answering. Rebuild the
        // tunnel with a fresh core instead of keeping a black-holed TUN.
        _scheduleRecovery(_l.errorCoreLost);
        return;
      }
      final tags = [for (final node in nodes) node.internalTag];
      try {
        await engine.requestUrlTest(tags);
      } catch (_) {
        // The auto-best pass below can still use the previous group state.
      }
      _scheduleAutoBestSelection(delay: const Duration(seconds: 1));
      // If no node answers the full round either, the tunnel is dead even
      // though the core is running: reconnect from scratch.
      await Future<void>.delayed(const Duration(seconds: 6));
      if (status != VpnStatus.connected ||
          !settings.autoSelect ||
          !autoMode) {
        return;
      }
      final anyAlive = nodes.any((node) {
        final d = _delays[node.internalTag];
        return d != null && d > 0 && d < autoBestMaxDelayMs;
      });
      if (!anyAlive) _scheduleRecovery(_l.errorCoreLost);
    } catch (_) {
      // Best-effort: the next watchdog tick retries.
    } finally {
      _nodeHealthProbeRunning = false;
    }
  }

  /// Recover after an unexpected core exit, a failed health check or a
  /// system resume.  Always serialized with user connect/disconnect actions.
  void _scheduleRecovery(String message) {
    if (!_autoReconnect || _recovering || _recoveryScheduled) return;
    _recoveryScheduled = true;
    unawaited(
      _enqueue(() async {
        if (_recovering) {
          _recoveryScheduled = false;
          return;
        }
        _recovering = true;
        try {
          if (!_autoReconnect) return;
          if (status == VpnStatus.disconnected && !engine.hasProcess) return;
          await _shutdownCore();
          if (status == VpnStatus.disconnected) return;
          status = VpnStatus.connecting;
          lastError = null;
          notifyListeners();
          await _recoverConnect(
            message,
            initialDelay: const Duration(milliseconds: 800),
          );
        } finally {
          _recovering = false;
          _recoveryScheduled = false;
        }
      }),
    );
  }

  Future<void> _recoverConnect(
    String failureMessage, {
    Duration initialDelay = Duration.zero,
  }) async {
    if (!activeProfiles.any(
      (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
    )) {
      await _shutdownCore();
      status = VpnStatus.error;
      lastError = _l.errorNoServersInActive;
      notifyListeners();
      return;
    }
    if (initialDelay > Duration.zero) {
      await Future<void>.delayed(initialDelay);
    }
    for (var attempt = 0; attempt < 4; attempt++) {
      if (!_autoReconnect) return;
      if (_isOffline) break;
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 1200 * attempt));
        if (!_autoReconnect) return;
      }
      status = VpnStatus.connecting;
      lastError = null;
      notifyListeners();
      try {
        await _connect(force: true);
      } catch (_) {
        // _connect already stored the error and stopped the core.
      }
      if (status == VpnStatus.connected) {
        _reconnectRetryTimer?.cancel();
        _reconnectRetryTimer = null;
        return;
      }
    }
    if (status == VpnStatus.connected) return;
    if (_autoReconnect) {
      // Keep trying in the background: no internet or a dead server must not
      // leave the app in a terminal error state. The retry timer is re-armed
      // until the tunnel is back, the network changes or the user disconnects.
      status = VpnStatus.connecting;
      lastError = null;
      notifyListeners();
      _armReconnectRetry(failureMessage);
      return;
    }
    if (status != VpnStatus.error) {
      status = VpnStatus.error;
      lastError = failureMessage;
    }
    notifyListeners();
  }

  void _armReconnectRetry(String failureMessage) {
    if (!_autoReconnect) return;
    _reconnectRetryTimer?.cancel();
    _reconnectRetryTimer = Timer(const Duration(seconds: 10), () {
      _reconnectRetryTimer = null;
      if (!_autoReconnect) return;
      if (status == VpnStatus.connected ||
          status == VpnStatus.disconnecting ||
          status == VpnStatus.disconnected) {
        return;
      }
      if (_recovering || _recoveryScheduled) {
        _armReconnectRetry(failureMessage);
        return;
      }
      _scheduleRecovery(failureMessage);
    });
  }

  /// Called from the Windows runner on WM_POWERBROADCAST (resume from sleep).
  ///
  /// After sleep the old TUN adapter and the core's outbound sockets are
  /// stale; leaving them up blackholes all traffic.  Kill the core (which
  /// removes TUN and immediately restores direct connectivity) and then
  /// rebuild the tunnel with a fresh core process if we were connected.
  Future<void> handleSystemResume() async {
    final wasConnected =
        status == VpnStatus.connected || status == VpnStatus.connecting;
    if (!wasConnected && !engine.hasProcess) return;
    if (_recovering || _recoveryScheduled) return;
    _recovering = true;
    _recoveryScheduled = true;
    if (wasConnected) {
      // Reflect the recovery immediately; the old TUN is about to be removed.
      status = VpnStatus.connecting;
      lastError = null;
      notifyListeners();
    }
    await _enqueue(() async {
      try {
        await _shutdownCore();
        if (!wasConnected) {
          if (status != VpnStatus.error) status = VpnStatus.disconnected;
          notifyListeners();
          return;
        }
        status = VpnStatus.connecting;
        lastError = null;
        notifyListeners();
        await _recoverConnect(
          _l.errorConnectFailed,
          initialDelay: const Duration(milliseconds: 1500),
        );
      } finally {
        _recovering = false;
        _recoveryScheduled = false;
      }
    });
  }

  void _cancelRuntimeListeners() {
    _resetAutoSelectionState();
    _networkRecheckTimer?.cancel();
    _networkRecheckTimer = null;
    _qualityTimer?.cancel();
    _qualityTimer = null;
    _downloadSpeeds.clear();
    _downloadSpeedAt.clear();
    _speedTestInFlight.clear();
    _lastQualityRoundAt = null;
    unawaited(_autoGroupSub?.cancel());
    unawaited(_systemSub?.cancel());
    _autoGroupSub = null;
    _systemSub = null;
    _autoGroup = null;
  }

  void _onAutoGroup(CoreAutoGroup group) {
    _autoGroup = group;
    var gotFreshSpeed = false;
    for (final item in group.items) {
      final tag = item.tag;
      if (tag.isEmpty) continue;
      if (item.type.isNotEmpty) _typeLabels[tag] = item.type;
      if (item.urlTestDelay > 0 && item.urlTestDelay < autoBestMaxDelayMs) {
        _delays[tag] = item.urlTestDelay;
      } else {
        _delays.remove(tag);
      }
      // Real transfer results are fresh only while not cached from an earlier
      // run and not still queued/running.
      if (item.downloadTesting || item.downloadQueued) {
        _speedTestInFlight.add(tag);
      } else {
        if (!item.downloadSpeedCached && item.downloadSpeed > 0) {
          final previous = _downloadSpeeds[tag];
          _downloadSpeeds[tag] = item.downloadSpeed;
          final wasTesting = _speedTestInFlight.remove(tag);
          if (previous != item.downloadSpeed ||
              wasTesting ||
              !_downloadSpeedAt.containsKey(tag)) {
            _downloadSpeedAt[tag] = DateTime.now();
            gotFreshSpeed = true;
          }
        } else {
          _downloadSpeeds.remove(tag);
          _downloadSpeedAt.remove(tag);
          _speedTestInFlight.remove(tag);
        }
      }
    }
    if (gotFreshSpeed) _finishQualityProbeUi();
    if (settings.autoSelect && autoMode && status == VpnStatus.connected) {
      _scheduleAutoBestSelection();
    }
    notifyListeners();
  }

  void _resetAutoSelectionState() {
    _autoBestTimer?.cancel();
    _autoBestTimer = null;
    _autoSelectedTag = null;
    _qualityTimer?.cancel();
    _qualityTimer = null;
    _qualityWaitStartedAt = null;
    _qualityProbeUiTimer?.cancel();
    _qualityProbeUiTimer = null;
    qualityProbeRunning = false;
    _subscriptionRecheckTimer?.cancel();
    _subscriptionRecheckTimer = null;
    _forceBestRecheckUntil = null;
    _lastNodeHealthProbeAt = null;
    _lastAutoSwitchAt = null;
  }

  /// Coalesce the burst of URL-test group updates into one selection pass.
  /// Existing timers are not pushed back: a steady stream of 500 ms group
  /// updates must not starve the first fast selection.
  void _scheduleAutoBestSelection({
    Duration delay = const Duration(milliseconds: 700),
  }) {
    if (!settings.autoSelect || !autoMode || status != VpnStatus.connected) {
      return;
    }
    if (_autoBestTimer != null) return;
    _autoBestTimer = Timer(delay, () {
      _autoBestTimer = null;
      unawaited(_applyFastestAutoBest());
    });
  }

  /// MA Proxy chooses the concrete best node instead of only pointing the
  /// selector at Hiddify's `lowest` balancer.
  ///
  /// Hiddify-core's `lowest` balancer keeps the first node that answers a real ping for 30 s
  /// (balancer `minStay`), even when another node is faster. During startup
  /// that makes the provisional first responder the server users see. The
  /// group's node delays are already fresh/updated by monitoring. With quality
  /// mode on, a fresh download speed (Hiddify SpeedTest) beats latency alone;
  /// on cellular, UDP-only nodes need such a measurement to be eligible. Later
  /// updates use small hysteresis margins to avoid reconnecting on jitter.
  Future<void> _applyFastestAutoBest() async {
    if (!settings.autoSelect ||
        !autoMode ||
        status != VpnStatus.connected ||
        _autoSelectInFlight ||
        _recovering) {
      return;
    }
    _pruneStaleSpeeds();
    if (await _maybeRotateProtocol()) return;
    final lowest = _autoGroup;
    final nodeTags = _autoEligibleTags();
    final udpOnlyTags = _udpOnlyNodeTags;
    final sshTags = _sshNodeTags;
    final mobile = mobileProfileActive;
    const useQuality = true;
    final forceBest =
        _forceBestRecheckUntil != null &&
        DateTime.now().isBefore(_forceBestRecheckUntil!);
    final best = fastestAutoCandidate(
      group: lowest,
      nodeTags: nodeTags,
      downloadSpeeds: _downloadSpeeds,
      udpOnlyTags: udpOnlyTags,
      sshTags: sshTags,
      preferredTags: _rotationPreferredTags(),
      currentTag: _autoSelectedTag,
      mobileProfile: mobile,
      useQuality: useQuality,
    );
    if (best == null) return;
    final currentTag = _autoSelectedTag;
    final current = autoCandidateForTag(
      group: lowest,
      tag: currentTag,
      nodeTags: nodeTags,
      downloadSpeeds: _downloadSpeeds,
      udpOnlyTags: udpOnlyTags,
      sshTags: sshTags,
      mobileProfile: mobile,
      useQuality: useQuality,
    );
    final lastSwitch = _lastAutoSwitchAt;
    if (current != null &&
        lastSwitch != null &&
        DateTime.now().difference(lastSwitch) < const Duration(seconds: 8)) {
      // Never churn the active tunnel faster than this, even if URL-test or
      // speed values arrive several times per second. A dead current node
      // (current == null) is still replaced immediately.
      return;
    }
    if (!shouldSwitchAutoCandidate(
      current: current,
      best: best,
      useQuality: useQuality,
      sshTags: sshTags,
      force: forceBest,
    )) {
      return;
    }
    _autoSelectInFlight = true;
    try {
      await engine.selectNode(best.tag);
      if (settings.autoSelect && autoMode && status == VpnStatus.connected) {
        _autoSelectedTag = best.tag;
        _lastAutoSwitchAt = DateTime.now();
        notifyListeners();
      }
    } catch (_) {
      // The node may have disappeared between two group updates. Keep the
      // current selection; the next update will try again.
    } finally {
      _autoSelectInFlight = false;
    }
  }

  Set<String> _rotationPreferredTags() {
    final protocol = settings.protocolRotationLast.trim().toLowerCase();
    if (settings.protocolRotationHours <= 0 ||
        !settings.protocolRotationPreferenceValid ||
        protocol.isEmpty) {
      return const {};
    }
    return {
      for (final node in nodes)
        if (node.type.toLowerCase() == protocol) node.internalTag,
    };
  }

  /// Round-robin between healthy ordinary protocols once every configured
  /// interval. SSH is never a rotation target: it stays governed by the
  /// reserve policy in fastestAutoCandidate.
  Future<bool> _maybeRotateProtocol() async {
    if (!settings.autoSelect ||
        !autoMode ||
        status != VpnStatus.connected ||
        _autoSelectInFlight ||
        _recovering ||
        settings.protocolRotationHours <= 0) {
      return false;
    }
    _pruneStaleSpeeds();
    final currentTag = _autoSelectedTag;
    final currentNode = currentTag == null ? null : _nodeByTag[currentTag];
    if (currentNode == null) return false;
    final currentProtocol = currentNode.type.toLowerCase();
    final now = DateTime.now();
    final last = settings.lastProtocolRotationAt;
    if (last == null) {
      settings.lastProtocolRotationAt = now.millisecondsSinceEpoch;
      // Only an actual rotation may narrow auto-best to a protocol. Merely
      // starting the timer must not lock the current (possibly slow) protocol.
      settings.protocolRotationLast = '';
      settings.protocolRotationPreferenceValid = false;
      await _saveSettings();
      return false;
    }
    if (now.millisecondsSinceEpoch - last <
        Duration(hours: settings.protocolRotationHours).inMilliseconds) {
      return false;
    }
    final group = _autoGroup;
    if (group == null) return false;
    final nodeTags = _autoEligibleTags();
    final sshTags = _sshNodeTags;
    final healthyTags = group.items
        .where(
          (item) =>
              item.urlTestDelay > 0 &&
              item.urlTestDelay < autoBestMaxDelayMs &&
              nodeTags.contains(item.tag),
        )
        .map((item) => item.tag)
        .toSet();
    final protocols = <String>{
      for (final node in nodes)
        if (healthyTags.contains(node.internalTag) &&
            !sshTags.contains(node.internalTag))
          node.type.toLowerCase(),
    };
    if (currentProtocol == 'ssh' ||
        protocols.isEmpty ||
        !protocols.contains(currentProtocol)) {
      // SSH fallback or no healthy ordinary protocol: do not override it.
      return false;
    }
    final sorted = protocols.toList()..sort();
    if (sorted.length <= 1) {
      settings.lastProtocolRotationAt = now.millisecondsSinceEpoch;
      settings.protocolRotationLast = '';
      settings.protocolRotationPreferenceValid = false;
      await _saveSettings();
      return false;
    }
    var index = sorted.indexOf(settings.protocolRotationLast.toLowerCase());
    if (index < 0) index = sorted.indexOf(currentProtocol);
    String nextProtocol;
    var attempts = 0;
    do {
      index = (index + 1) % sorted.length;
      nextProtocol = sorted[index];
      attempts++;
    } while (nextProtocol == currentProtocol && attempts < sorted.length);
    if (nextProtocol == currentProtocol) return false;
    final nextTags = {
      for (final node in nodes)
        if (node.type.toLowerCase() == nextProtocol) node.internalTag,
    };
    final filtered = CoreAutoGroup(
      tag: group.tag,
      selectedTag: group.selectedTag,
      items: group.items
          .where((item) => nextTags.contains(item.tag))
          .toList(),
    );
    final best = fastestAutoCandidate(
      group: filtered,
      nodeTags: nodeTags,
      downloadSpeeds: _downloadSpeeds,
      udpOnlyTags: _udpOnlyNodeTags,
      sshTags: sshTags,
      currentTag: currentTag,
      mobileProfile: mobileProfileActive,
      useQuality: true,
    );
    if (best == null || best.tag == currentTag) return false;
    _autoSelectInFlight = true;
    try {
      await engine.selectNode(best.tag);
      _autoSelectedTag = best.tag;
      _lastAutoSwitchAt = DateTime.now();
      settings.protocolRotationLast = nextProtocol;
      settings.protocolRotationPreferenceValid = true;
      settings.lastProtocolRotationAt = now.millisecondsSinceEpoch;
      await _saveSettings();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    } finally {
      _autoSelectInFlight = false;
    }
  }

  Duration get _qualityRoundInterval => mobileProfileActive
      ? const Duration(minutes: 5)
      : const Duration(minutes: 15);

  Duration get _speedFreshness => mobileProfileActive
      ? const Duration(minutes: 10)
      : const Duration(minutes: 30);

  void _pruneStaleSpeeds() {
    final cutoff = DateTime.now().subtract(_speedFreshness);
    final stale = [
      for (final entry in _downloadSpeedAt.entries)
        if (entry.value.isBefore(cutoff)) entry.key,
    ];
    for (final tag in stale) {
      _downloadSpeeds.remove(tag);
      _downloadSpeedAt.remove(tag);
      _speedTestInFlight.remove(tag);
    }
  }

  void _beginQualityProbeUi() {
    _qualityProbeUiTimer?.cancel();
    qualityProbeRunning = true;
    _qualityProbeUiTimer = Timer(const Duration(seconds: 15), () {
      _qualityProbeUiTimer = null;
      qualityProbeRunning = false;
      notifyListeners();
    });
    notifyListeners();
  }

  void _finishQualityProbeUi() {
    if (!qualityProbeRunning) return;
    _qualityProbeUiTimer?.cancel();
    _qualityProbeUiTimer = null;
    qualityProbeRunning = false;
    notifyListeners();
  }

  /// Runs Hiddify's real download SpeedTest for all URL-tested candidates.
  /// URL tests stay cheap and frequent (60 s on Android); the transfer probe is
  /// heavier, so a round is throttled and capped at twelve nodes plus the
  /// current one. The round waits for URL results for all selectable nodes
  /// (up to 30 s) so a single early responder cannot become the only measured
  /// node.
  void _scheduleQualityRound({
    Duration? delay,
    bool allowManual = false,
    bool immediate = false,
  }) {
    _qualityTimer?.cancel();
    _qualityTimer = null;
    if (status != VpnStatus.connected) {
      return;
    }
    if (!allowManual && (!settings.autoSelect || !autoMode)) {
      return;
    }
    _qualityTimer = Timer(delay ?? _qualityRoundInterval, () {
      _qualityTimer = null;
      unawaited(
        _startQualityRound(allowManual: allowManual, immediate: immediate),
      );
    });
  }

  Future<void> _startQualityRound({
    bool allowManual = false,
    bool immediate = false,
  }) async {
    if (status != VpnStatus.connected) {
      return;
    }
    if (!allowManual && (!settings.autoSelect || !autoMode)) {
      return;
    }
    final lowest = _autoGroup;
    if (lowest == null) {
      _scheduleQualityRound(
        delay: immediate
            ? const Duration(milliseconds: 500)
            : const Duration(seconds: 3),
        allowManual: allowManual,
        immediate: immediate,
      );
      return;
    }
    final eligible = _autoEligibleTags();
    final selectable = lowest.items
        .where((item) => eligible.contains(item.tag))
        .toList();
    final items =
        selectable
            .where(
              (item) =>
                  item.urlTestDelay > 0 &&
                  item.urlTestDelay < autoBestMaxDelayMs,
            )
            .toList()
          ..sort((a, b) => a.urlTestDelay.compareTo(b.urlTestDelay));

    // The first URL test that finishes is often the provisional first node
    // (Mieru in the reported profile). Testing only that node made it the only
    // measured candidate and auto-best stayed on it. Wait until URL-test delays
    // exist for every selectable node (at most 30 s), then test the whole set.
    final now = DateTime.now();
    final current = _autoSelectedTag;
    final hasCurrent =
        current != null && _nodeByTag.containsKey(current);
    final allHaveDelays =
        selectable.isNotEmpty && items.length >= selectable.length;
    if (!immediate && !allHaveDelays) {
      _qualityWaitStartedAt ??= now;
      if (now.difference(_qualityWaitStartedAt!) <
          const Duration(seconds: 30)) {
        _scheduleQualityRound(
          delay: const Duration(seconds: 2),
          allowManual: allowManual,
          immediate: immediate,
        );
        return;
      }
    }
    if (items.isEmpty && !(immediate && hasCurrent)) {
      _scheduleQualityRound(
        delay: immediate
            ? const Duration(seconds: 1)
            : const Duration(seconds: 3),
        allowManual: allowManual,
        immediate: immediate,
      );
      return;
    }
    _qualityWaitStartedAt = null;
    final tags = <String>[];
    for (final item in items) {
      if (tags.length >= 12) break;
      if (!tags.contains(item.tag)) tags.add(item.tag);
    }
    if (current != null &&
        _nodeByTag.containsKey(current) &&
        !tags.contains(current)) {
      tags.add(current);
    }
    if (tags.isEmpty) {
      _scheduleQualityRound(
        delay: immediate
            ? const Duration(seconds: 1)
            : const Duration(seconds: 3),
        allowManual: allowManual,
        immediate: immediate,
      );
      return;
    }
    _lastQualityRoundAt = DateTime.now();
    for (final tag in tags) {
      unawaited(
        engine
            .requestDownloadTest(tag, size: 128 * 1024)
            .catchError((Object _) {}),
      );
    }
    notifyListeners();
    if (settings.autoSelect && autoMode) {
      _scheduleQualityRound();
    }
  }

  Future<void> _applyInitialSelection() async {
    final auto = settings.autoSelect && autoMode;
    if (!auto) {
      final target =
          manualNodeTag != null && _nodeByTag.containsKey(manualNodeTag)
          ? manualNodeTag!
          : (nodes.isEmpty ? null : nodes.first.internalTag);
      if (target == null) return;
      if (!auto && manualNodeTag == null && _nodeByTag.containsKey(target)) {
        manualNodeTag = target;
      }
      try {
        await engine.selectNode(target);
        return;
      } catch (_) {
        // The selected node disappeared; fall through to auto.
      }
    }
    try {
      await engine.selectAuto();
    } catch (_) {
      // A profile with a single proxy may have no automatic group; a backend
      // may already have selected its only node.
    }
    if (auto) {
      // Let the first batch of URL-test results arrive, then replace the
      // provisional lowest-group pick with the actual fastest measured node.
      _scheduleAutoBestSelection(delay: const Duration(milliseconds: 900));
      _scheduleQualityRound(delay: const Duration(seconds: 3));
    }
  }

  Future<void> selectAuto() async {
    if (!settings.autoSelect) return;
    _resetAutoSelectionState();
    autoMode = true;
    manualNodeTag = null;
    notifyListeners();
    if (status == VpnStatus.connected) {
      try {
        await engine.selectAuto();
      } catch (_) {
        if (nodes.isNotEmpty) {
          try {
            await engine.selectNode(nodes.first.internalTag);
          } catch (_) {}
        }
      }
      _scheduleAutoBestSelection(delay: const Duration(milliseconds: 500));
      _scheduleQualityRound(delay: const Duration(seconds: 2));
    }
  }

  Future<void> selectNode(VpnNode node) async {
    _resetAutoSelectionState();
    autoMode = false;
    manualNodeTag = node.internalTag;
    settings.autoSelect = false;
    settings.selectedNodeTag = node.internalTag;
    await _saveSettings();
    notifyListeners();
    if (status == VpnStatus.connected) {
      try {
        await engine.selectNode(node.internalTag);
        lastError = null;
      } catch (error) {
        lastError = error is CoreException ? error.toString() : '$error';
        notifyListeners();
        rethrow;
      }
    }
  }

  Future<void> requestUrlTest() async {
    if (status != VpnStatus.connected) {
      throw CoreException(_l.errorPingNeedsConnection);
    }
    if (isTestingPings || nodes.isEmpty) return;
    isTestingPings = true;
    _pingStateTimer?.cancel();
    _pingStateTimer = Timer(const Duration(seconds: 7), () {
      if (!isTestingPings) return;
      isTestingPings = false;
      notifyListeners();
    });
    notifyListeners();
    try {
      await engine.requestUrlTest([for (final node in nodes) node.internalTag]);
    } catch (_) {
      _pingStateTimer?.cancel();
      _pingStateTimer = null;
      isTestingPings = false;
      notifyListeners();
      rethrow;
    }
  }

  /// Manual "check now" from Diagnostics: re-test URL availability and queue a
  /// fresh real-transfer probe for auto-best candidates.
  Future<void> refreshQualityNow({bool forceBest = false}) async {
    if (status != VpnStatus.connected || nodes.isEmpty) return;
    if (qualityProbeRunning) return;
    if (forceBest) {
      _forceBestRecheckUntil = DateTime.now().add(const Duration(seconds: 90));
    }
    _beginQualityProbeUi();
    final tags = [for (final node in nodes) node.internalTag];
    // Fire the URL test in the background.  Diagnostics shows progress and
    // starts download probes for nodes that already have a known delay instead
    // of blocking the dialog for the URL-test RPC + the 30 s all-nodes gate.
    unawaited(
      engine.requestUrlTest(tags).catchError((Object _) {
        // Diagnostics is best-effort; the regular interval will retry.
      }),
    );
    final auto = settings.autoSelect && autoMode;
    if (auto) {
      _scheduleAutoBestSelection(delay: const Duration(seconds: 1));
    }
    // Diagnostics must be able to measure speed even when the user chose a
    // concrete node. Auto-best is not affected by this manual probe round.
    _scheduleQualityRound(
      delay: const Duration(milliseconds: 250),
      allowManual: !auto,
      immediate: true,
    );
    notifyListeners();
  }

  /// A successful subscription check is also a signal to re-evaluate the
  /// current protocol. Give the core a moment to settle (a reconnect may just
  /// have happened), then re-test URL availability and queue fresh speed
  /// probes. During the following 90 seconds auto-best may switch on any
  /// strict quality-score improvement without the usual 15% hysteresis; if
  /// the current node remains the best, it is left untouched.
  void _schedulePostSubscriptionRecheck() {
    if (!settings.autoSelect || !autoMode || status != VpnStatus.connected) {
      return;
    }
    _subscriptionRecheckTimer?.cancel();
    _subscriptionRecheckTimer = Timer(const Duration(milliseconds: 800), () {
      _subscriptionRecheckTimer = null;
      if (status == VpnStatus.connected) {
        unawaited(refreshQualityNow(forceBest: true));
      }
    });
  }

  void _rebuildNodes() {
    final next = <VpnNode>[];
    for (final profile in store.profiles) {
      if (profile.active) next.addAll(profile.nodes);
    }
    nodes = next;
    _nodeByTag
      ..clear()
      ..addEntries(next.map((node) => MapEntry(node.internalTag, node)));
    if (!settings.autoSelect) {
      // With auto-select off a concrete server is always selected: keep the
      // user's choice when it still exists, otherwise take the first node of
      // the merged active subscriptions.
      autoMode = false;
      if (manualNodeTag == null || !_nodeByTag.containsKey(manualNodeTag)) {
        final saved = settings.selectedNodeTag;
        manualNodeTag = (saved != null && _nodeByTag.containsKey(saved))
            ? saved
            : (next.isEmpty ? null : next.first.internalTag);
      }
      if (settings.selectedNodeTag != manualNodeTag) {
        settings.selectedNodeTag = manualNodeTag;
        unawaited(_saveSettings());
      }
    } else if (manualNodeTag != null &&
        !_nodeByTag.containsKey(manualNodeTag)) {
      manualNodeTag = null;
      autoMode = true;
    }
    _delays.removeWhere((key, _) => !_nodeByTag.containsKey(key));
    _typeLabels.removeWhere((key, _) => !_nodeByTag.containsKey(key));
    if (_autoSelectedTag != null && !_nodeByTag.containsKey(_autoSelectedTag)) {
      _resetAutoSelectionState();
    }
    if (settings.autoSelect && autoMode && status == VpnStatus.connected) {
      _scheduleAutoBestSelection();
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Subscriptions

  Future<VpnProfile> importFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      throw CoreException(_l.errorClipboardEmpty);
    }
    if (_looksLikeUrl(text)) {
      return importFromUrl(text);
    }
    return importFromContent(
      content: text,
      kind: ProfileKind.clipboard,
      name: _nameFromContent(text),
    );
  }

  Future<VpnProfile> importFromFile(String path, {String? name}) async {
    final file = File(path);
    if (!await file.exists()) {
      throw CoreException(_l.errorFileNotFound);
    }
    final content = await file.readAsString();
    return importFromContent(
      content: content,
      kind: ProfileKind.file,
      name: name ?? p.basenameWithoutExtension(path),
    );
  }

  Future<VpnProfile> importFromUrl(String url) async {
    final trimmed = url.trim();
    if (!_looksLikeUrl(trimmed)) {
      throw CoreException(_l.errorInvalidUrl);
    }
    await _ensureEngine();
    final fetched = await engine.fetchSubscription(trimmed);
    final parsed = await engine.parseContent(fetched.content);
    _requireNonEmpty(parsed);
    final existing = store.findByUrl(trimmed);
    if (existing != null) {
      existing.rawContent = fetched.content;
      existing.outbounds = parsed.outbounds;
      existing.endpoints = parsed.endpoints;
      existing.updatedAt = DateTime.now();
      existing.lastError = null;
      await store.save();
      _rebuildNodes();
      await _reconnectIfConnected();
      _scheduleIdleCoreShutdown();
      _schedulePostSubscriptionRecheck();
      return existing;
    }
    final profile = store.create(
      kind: ProfileKind.url,
      name: _uniqueName(fetched.title ?? _nameFromUrl(trimmed)),
      rawContent: fetched.content,
      outbounds: parsed.outbounds,
      endpoints: parsed.endpoints,
      url: trimmed,
    );
    await store.save();
    _rebuildNodes();
    await _reconnectIfConnected();
    _scheduleIdleCoreShutdown();
    _schedulePostSubscriptionRecheck();
    return profile;
  }

  Future<VpnProfile> importFromContent({
    required String content,
    required ProfileKind kind,
    required String name,
  }) async {
    if (content.trim().isEmpty) {
      throw CoreException(_l.errorEmptyContent);
    }
    await _ensureEngine();
    final parsed = await engine.parseContent(content);
    _requireNonEmpty(parsed);
    final profile = store.create(
      kind: kind,
      name: _uniqueName(
        name.trim().isEmpty ? _l.defaultProfileName : name.trim(),
      ),
      rawContent: content,
      outbounds: parsed.outbounds,
      endpoints: parsed.endpoints,
    );
    await store.save();
    _rebuildNodes();
    await _reconnectIfConnected();
    _scheduleIdleCoreShutdown();
    return profile;
  }

  /// Attaches a subscription URL to a snapshot profile (imported from a file
  /// or the clipboard), then refreshes it once so hourly auto-update and the
  /// Refresh button work for it.
  Future<void> setProfileUrl(VpnProfile profile, String url) async {
    final trimmed = url.trim();
    if (!_looksLikeUrl(trimmed)) {
      throw CoreException(_l.errorInvalidUrl);
    }
    profile.url = trimmed;
    profile.kind = ProfileKind.url;
    await store.save();
    notifyListeners();
    await updateProfile(profile);
  }

  Future<void> updateProfile(VpnProfile profile) async {
    final url = profile.url?.trim();
    if (url == null || url.isEmpty) {
      throw CoreException(_l.errorNotLink);
    }
    try {
      await _ensureEngine();
      final fetched = await engine.fetchSubscription(url);
      final parsed = await engine.parseContent(fetched.content);
      _requireNonEmpty(parsed);
      profile
        ..rawContent = fetched.content
        ..outbounds = parsed.outbounds
        ..endpoints = parsed.endpoints
        ..updatedAt = DateTime.now()
        ..lastError = null;
      await store.save();
      _rebuildNodes();
      await _reconnectIfConnected();
      _scheduleIdleCoreShutdown();
      _schedulePostSubscriptionRecheck();
    } catch (error) {
      profile.lastError = error.toString();
      await store.save();
      notifyListeners();
      _scheduleIdleCoreShutdown();
      rethrow;
    }
  }

  Future<void> toggleProfileActive(VpnProfile profile) async {
    profile.active = !profile.active;
    await store.save();
    _rebuildNodes();
    await _reconnectIfConnected();
  }

  Future<void> deleteProfile(VpnProfile profile) async {
    await store.remove(profile);
    _rebuildNodes();
    await _reconnectIfConnected();
  }

  Future<void> renameProfile(VpnProfile profile, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    profile.name = trimmed;
    await store.save();
    _rebuildNodes();
  }

  void _requireNonEmpty(CoreParsedProfile parsed) {
    if (parsed.outbounds.isEmpty && parsed.endpoints.isEmpty) {
      throw CoreException(_l.errorNoServersFound);
    }
  }

  // ---------------------------------------------------------------------------
  // Settings

  Future<void> setDnsPreset(String preset) async {
    if (settings.dnsPreset == preset) return;
    settings.dnsPreset = preset;
    settings.dnsPresetExplicit = true;
    await _settingsChanged(reconnect: true);
  }

  Future<void> setCustomDns(String address) async {
    settings.customDns = address.trim();
    if (settings.dnsPreset != 'custom') settings.dnsPreset = 'custom';
    settings.dnsPresetExplicit = true;
    await _settingsChanged(reconnect: true);
  }

  Future<void> setThemeMode(String mode) async {
    settings.themeMode = mode;
    await _saveSettings();
    notifyListeners();
  }

  /// Enables or disables the "Auto (best)" selection feature.
  ///
  /// With the feature off the user picks a concrete server; the current
  /// auto-selected server is kept as the manual choice when it is known, so
  /// disabling auto-select does not move an active connection.
  Future<void> setAutoSelect(bool enabled) async {
    if (settings.autoSelect == enabled) return;
    final current = displayedNode;
    _resetAutoSelectionState();
    settings.autoSelect = enabled;
    if (enabled) {
      autoMode = true;
      manualNodeTag = null;
    } else {
      autoMode = false;
      manualNodeTag =
          (current != null && _nodeByTag.containsKey(current.internalTag))
          ? current.internalTag
          : (nodes.isEmpty ? null : nodes.first.internalTag);
      settings.selectedNodeTag = manualNodeTag;
    }
    await _saveSettings();
    notifyListeners();
    if (status == VpnStatus.connected) {
      if (enabled) {
        try {
          await engine.selectAuto();
          lastError = null;
        } catch (error) {
          lastError = error is CoreException ? error.toString() : '$error';
        }
        _scheduleAutoBestSelection(delay: const Duration(milliseconds: 500));
        _scheduleQualityRound(delay: const Duration(seconds: 2));
        notifyListeners();
      } else if (manualNodeTag != null) {
        try {
          await engine.selectNode(manualNodeTag!);
          lastError = null;
        } catch (error) {
          lastError = error is CoreException ? error.toString() : '$error';
        }
        notifyListeners();
      }
    }
  }

  Future<void> setProtocolRotationHours(int hours) async {
    if (settings.protocolRotationHours == hours) return;
    settings.protocolRotationHours = hours;
    if (hours > 0) {
      settings.lastProtocolRotationAt = DateTime.now().millisecondsSinceEpoch;
      settings.protocolRotationLast = '';
      settings.protocolRotationPreferenceValid = false;
    } else {
      settings.protocolRotationLast = '';
      settings.protocolRotationPreferenceValid = false;
    }
    await _saveSettings();
    notifyListeners();
    if (hours > 0 &&
        status == VpnStatus.connected &&
        settings.autoSelect &&
        autoMode) {
      _scheduleAutoBestSelection(delay: const Duration(milliseconds: 500));
    }
  }

  Future<void> setMobileProfile(bool enabled) async {
    if (settings.mobileProfile == enabled) return;
    settings.mobileProfile = enabled;
    await _saveSettings();
    notifyListeners();
    if (Platform.isAndroid) {
      // url-test-interval changes between 60 s (profile on) and 300 s.
      await _settingsChanged(reconnect: true);
      return;
    }
    if (status == VpnStatus.connected && settings.autoSelect && autoMode) {
      _scheduleAutoBestSelection(delay: const Duration(milliseconds: 300));
      _scheduleQualityRound(delay: const Duration(seconds: 1));
    }
  }

  Future<void> setRussianTestUrl(String value) async {
    final trimmed = value.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw CoreException('Укажите корректный http(s)-адрес проверки');
    }
    if (settings.russianTestUrl == trimmed) return;
    settings.russianTestUrl = trimmed;
    settings.russianTestUrlExplicit = true;
    await _settingsChanged(reconnect: true);
  }

  Future<void> setTlsFragment(bool enabled) async {
    if (settings.tlsFragment == enabled) return;
    settings.tlsFragment = enabled;
    await _settingsChanged(reconnect: true);
  }

  Future<void> setTlsAdvanced({
    required String fragmentSize,
    required String fragmentSleep,
    required bool mixedSniCase,
    required bool spoof,
    required String spoofSni,
    required String spoofMethod,
    required int spoofTtl,
  }) async {
    final nextFragmentSize = normalizeRange(fragmentSize, '10-100', max: 60000);
    final nextFragmentSleep = normalizeRange(
      fragmentSleep,
      '50-200',
      max: 60000,
    );
    final nextSpoofMethod = AppSettings.spoofMethods.contains(spoofMethod)
        ? spoofMethod
        : 'wrong-sequence';
    final nextSpoofSni = spoofSni.trim().isEmpty
        ? 'www.google.com'
        : spoofSni.trim();
    final nextSpoofTtl = spoofTtl >= 1 && spoofTtl <= 255 ? spoofTtl : 8;
    if (settings.tlsFragmentSize == nextFragmentSize &&
        settings.tlsFragmentSleep == nextFragmentSleep &&
        settings.tlsMixedSniCase == mixedSniCase &&
        settings.tlsSpoofEnabled == spoof &&
        settings.tlsSpoofSni == nextSpoofSni &&
        settings.tlsSpoofMethod == nextSpoofMethod &&
        settings.tlsSpoofTtl == nextSpoofTtl) {
      return;
    }
    settings.tlsFragmentSize = nextFragmentSize;
    settings.tlsFragmentSleep = nextFragmentSleep;
    settings.tlsMixedSniCase = mixedSniCase;
    settings.tlsSpoofEnabled = spoof;
    settings.tlsSpoofSni = nextSpoofSni;
    settings.tlsSpoofMethod = nextSpoofMethod;
    settings.tlsSpoofTtl = nextSpoofTtl;
    await _settingsChanged(reconnect: true);
  }

  /// 'ruDirect' keeps Russian sites direct; 'allProxy' sends every domain
  /// through the selected proxy.
  Future<void> setDomainMode(String mode) async {
    final normalized = mode == 'allProxy' ? 'allProxy' : 'ruDirect';
    if (settings.domainMode == normalized) return;
    settings.domainMode = normalized;
    await _settingsChanged(reconnect: true);
  }

  Future<void> setLanguage(String language) async {
    final normalized = language == 'en' ? 'en' : 'ru';
    if (settings.language == normalized) return;
    settings.language = normalized;
    await _saveSettings();
    lastError = null;
    notifyListeners();
    // Android: keep the persistent VPN notification's language in sync.
    if (Platform.isAndroid && engine is AndroidCoreBackend) {
      await (engine as AndroidCoreBackend).configureAndroid(
        perAppEnabled: settings.perAppEnabled,
        perAppMode: 'include',
        perAppPackages: settings.perAppPackages,
        language: settings.language,
      );
    }
    // Retry the autostart setup so a stored failure is re-worded in the new
    // language (and a previously failed task gets another chance).
    await _applyAutostart();
  }

  Future<void> setAutoStart(bool enabled) async {
    settings.autoStart = enabled;
    await _saveSettings();
    await _applyAutostart();
    notifyListeners();
  }

  /// How often URL subscriptions are refreshed in the background.
  /// `0` disables automatic checks.
  Future<void> setAutoUpdateMinutes(int minutes) async {
    final normalized = AppSettings.autoUpdateChoices.contains(minutes)
        ? minutes
        : 60;
    if (settings.autoUpdateMinutes == normalized) return;
    settings.autoUpdateMinutes = normalized;
    await _saveSettings();
    _restartAutoUpdateTimer();
    notifyListeners();
    if (normalized > 0) {
      // Check right away (only stale subscriptions are fetched).
      _autoUpdateImmediateTimer?.cancel();
      _autoUpdateImmediateTimer = Timer(const Duration(seconds: 2), () {
        unawaited(_autoUpdateTick());
      });
    }
  }

  void _restartAutoUpdateTimer() {
    _autoUpdateTimer?.cancel();
    _autoUpdateTimer = null;
    _autoUpdateStartupTimer?.cancel();
    _autoUpdateStartupTimer = null;
    _autoUpdateImmediateTimer?.cancel();
    _autoUpdateImmediateTimer = null;
    _autoUpdateRetryTimer?.cancel();
    _autoUpdateRetryTimer = null;
    _nextAutoUpdateRetryAt = null;
    _autoUpdateFailures = 0;
    final minutes = settings.autoUpdateMinutes;
    if (minutes <= 0) return;
    _autoUpdateTimer = Timer.periodic(
      Duration(minutes: minutes),
      (_) => unawaited(_autoUpdateTick()),
    );
  }

  /// Keeps the last good subscription on failure and retries with a bounded
  /// exponential backoff instead of waiting a whole refresh interval.
  void _scheduleAutoUpdateRetry() {
    _autoUpdateRetryTimer?.cancel();
    _autoUpdateRetryTimer = null;
    if (settings.autoUpdateMinutes <= 0) return;
    const delays = [2, 5, 10, 20, 30];
    final index = (_autoUpdateFailures - 1).clamp(0, delays.length - 1);
    final wait = Duration(minutes: delays[index]);
    _nextAutoUpdateRetryAt = DateTime.now().add(wait);
    _autoUpdateRetryTimer = Timer(wait, () {
      _autoUpdateRetryTimer = null;
      _nextAutoUpdateRetryAt = null;
      unawaited(_autoUpdateTick());
    });
  }

  /// Hourly (or per Settings interval) background refresh of URL
  /// subscriptions.  Only subscriptions whose `updatedAt` is older than the
  /// interval are fetched; snapshots without a URL are left untouched.
  Future<void> _autoUpdateTick({bool checkStale = true}) async {
    if (_autoUpdateRunning || isBusy || _recovering) return;
    final minutes = settings.autoUpdateMinutes;
    // A manual "Проверить сейчас" refresh must work even when the periodic
    // auto-update interval is switched off.
    if (minutes <= 0 && checkStale) return;
    final now = DateTime.now();
    final interval = Duration(minutes: minutes);
    final threshold = interval - const Duration(seconds: 30);
    final targets = store.profiles.where((profile) {
      final url = profile.url?.trim() ?? '';
      if (url.isEmpty) return false;
      if (!checkStale) return true;
      final updated = profile.updatedAt;
      if (updated == null) return true;
      return now.difference(updated) >= threshold;
    }).toList();
    if (targets.isEmpty) {
      if (!checkStale) {
        _lastAutoUpdateCheckAt = DateTime.now();
        _autoUpdateError = null;
        notifyListeners();
      }
      return;
    }
    _autoUpdateRunning = true;
    notifyListeners();
    var changedAny = false;
    var changedActive = false;
    String? failure;
    var successCount = 0;
    try {
      await _ensureEngine();
      for (final profile in targets) {
        final url = profile.url!.trim();
        try {
          final fetched = await engine.fetchSubscription(url);
          final parsed = await engine.parseContent(fetched.content);
          _requireNonEmpty(parsed);
          final nodesChanged =
              jsonEncode(profile.outbounds) != jsonEncode(parsed.outbounds) ||
              jsonEncode(profile.endpoints) != jsonEncode(parsed.endpoints);
          profile
            ..rawContent = fetched.content
            ..outbounds = parsed.outbounds
            ..endpoints = parsed.endpoints
            ..updatedAt = DateTime.now()
            ..lastError = null;
          successCount++;
          if (nodesChanged) {
            changedAny = true;
            if (profile.active) changedActive = true;
          }
        } catch (error) {
          final message = error is CoreException ? error.toString() : '$error';
          profile.lastError = message;
          failure ??= message;
        }
      }
      await store.save();
      if (changedAny) _rebuildNodes();
      _lastAutoUpdateCheckAt = DateTime.now();
      _autoUpdateError = failure;
      if (failure == null) {
        _autoUpdateFailures = 0;
        _autoUpdateRetryTimer?.cancel();
        _autoUpdateRetryTimer = null;
        _nextAutoUpdateRetryAt = null;
      } else if (checkStale) {
        _autoUpdateFailures++;
        _scheduleAutoUpdateRetry();
      }
      notifyListeners();
      if (changedActive && status == VpnStatus.connected && !headlessSession) {
        await _reconnectIfConnected();
      } else if (changedActive && headlessSession) {
        // Keep the Always-on tunnel up; the updated nodes are used on the
        // next normal reconnect.
        unawaited(
          AndroidBridge.debugLog(
            'auto-update: nodes changed during headless session; keeping tunnel',
          ),
        );
      }
      if (successCount > 0) _schedulePostSubscriptionRecheck();
    } catch (error) {
      // The core could not be started; profiles stay as they are and the
      // next timer tick tries again.
      _lastAutoUpdateCheckAt = DateTime.now();
      _autoUpdateError = '$error';
      if (checkStale) {
        _autoUpdateFailures++;
        _scheduleAutoUpdateRetry();
      }
      notifyListeners();
    } finally {
      _autoUpdateRunning = false;
      notifyListeners();
      _scheduleIdleCoreShutdown();
    }
  }

  /// Releases the core process shortly after the last background operation
  /// when the VPN is not connected.  Reconnecting starts a fresh core.
  void _scheduleIdleCoreShutdown() {
    if (status == VpnStatus.connected ||
        status == VpnStatus.connecting ||
        status == VpnStatus.disconnecting) {
      return;
    }
    _idleShutdownTimer?.cancel();
    _idleShutdownTimer = Timer(const Duration(seconds: 4), () {
      _idleShutdownTimer = null;
      if (status == VpnStatus.connected ||
          status == VpnStatus.connecting ||
          status == VpnStatus.disconnecting ||
          _autoUpdateRunning) {
        return;
      }
      if (!engine.hasProcess) return;
      unawaited(
        _enqueue(() async {
          if (status == VpnStatus.connected ||
              status == VpnStatus.connecting ||
              status == VpnStatus.disconnecting ||
              _autoUpdateRunning) {
            return;
          }
          await _shutdownCore();
          notifyListeners();
        }),
      );
    });
  }

  /// Stops the engine gracefully when the user quits from the tray.
  Future<void> shutdown() async {
    _autoUpdateTimer?.cancel();
    _autoUpdateTimer = null;
    _autoUpdateStartupTimer?.cancel();
    _autoUpdateStartupTimer = null;
    _updateCheckStartupTimer?.cancel();
    _updateCheckStartupTimer = null;
    _backgroundCheckStartupTimer?.cancel();
    _backgroundCheckStartupTimer = null;
    _backgroundCheckTimer?.cancel();
    _backgroundCheckTimer = null;
    _autoUpdateImmediateTimer?.cancel();
    _autoUpdateImmediateTimer = null;
    _autoUpdateRetryTimer?.cancel();
    _autoUpdateRetryTimer = null;
    _nextAutoUpdateRetryAt = null;
    _idleShutdownTimer?.cancel();
    _idleShutdownTimer = null;
    _trafficTimer?.cancel();
    _trafficTimer = null;
    _trafficFirstTimer?.cancel();
    _trafficFirstTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _reconnectRetryTimer?.cancel();
    _reconnectRetryTimer = null;
    _autoReconnect = false;
    _pingStateTimer?.cancel();
    _pingStateTimer = null;
    _qualityTimer?.cancel();
    _qualityTimer = null;
    _qualityWaitStartedAt = null;
    _subscriptionRecheckTimer?.cancel();
    _subscriptionRecheckTimer = null;
    _forceBestRecheckUntil = null;
    unawaited(_networkEventsSub?.cancel());
    _networkEventsSub = null;
    try {
      await engine.shutdown().timeout(const Duration(seconds: 9));
    } catch (_) {
      // The app is exiting anyway.
    }
  }

  Future<void> setPerAppEnabled(bool enabled) async {
    settings.perAppEnabled = enabled;
    await _settingsChanged(reconnect: true);
  }

  Future<void> addPerAppPath(String path) async {
    final normalized = path.trim();
    if (normalized.isEmpty) return;
    if (settings.perAppPaths.any(
      (item) => item.toLowerCase() == normalized.toLowerCase(),
    )) {
      return;
    }
    settings.perAppPaths = [...settings.perAppPaths, normalized];
    await _settingsChanged(reconnect: true);
  }

  Future<void> addPerAppPaths(Iterable<String> paths) async {
    final existing = settings.perAppPaths
        .map((item) => item.toLowerCase())
        .toSet();
    final added = <String>[];
    for (final raw in paths) {
      final path = raw.trim();
      if (path.isEmpty) continue;
      if (existing.add(path.toLowerCase())) added.add(path);
    }
    if (added.isEmpty) return;
    settings.perAppPaths = [...settings.perAppPaths, ...added];
    settings.perAppEnabled = true;
    await _settingsChanged(reconnect: true);
  }

  Future<void> removePerAppPath(String path) async {
    settings.perAppPaths = [
      for (final item in settings.perAppPaths)
        if (item != path) item,
    ];
    if (settings.perAppPaths.isEmpty) settings.perAppEnabled = false;
    await _settingsChanged(reconnect: true);
  }

  /// Android per-app allowlist: package names (e.g. `org.telegram.messenger`).
  /// Only these apps enter the VPN tunnel; every other app stays direct.
  Future<void> addPerAppPackages(Iterable<String> packages) async {
    final existing = settings.perAppPackages.toSet();
    final added = <String>[];
    for (final raw in packages) {
      final package = raw.trim();
      if (package.isEmpty) continue;
      if (existing.add(package)) added.add(package);
    }
    if (added.isEmpty) return;
    settings.perAppPackages = [...settings.perAppPackages, ...added];
    settings.perAppEnabled = true;
    await _settingsChanged(reconnect: true);
  }

  Future<void> removePerAppPackage(String package) async {
    settings.perAppPackages = [
      for (final item in settings.perAppPackages)
        if (item != package) item,
    ];
    if (settings.perAppPackages.isEmpty) settings.perAppEnabled = false;
    await _settingsChanged(reconnect: true);
  }

  Future<void> _settingsChanged({required bool reconnect}) async {
    _settingsDirty = true;
    await _saveSettings();
    notifyListeners();
    if (reconnect) await _reconnectIfConnected();
  }

  // ---------------------------------------------------------------------------
  // Helpers

  String? get coreLogPath {
    try {
      return engine.paths.coreLogFile.path;
    } catch (_) {
      return null;
    }
  }

  void clearLastError() {
    lastError = null;
    if (status == VpnStatus.error) status = VpnStatus.disconnected;
    notifyListeners();
  }

  static bool _looksLikeUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  /// TUN creation, autostart and other privileged operations fail with these
  /// messages when the process does not hold the administrator token.  The
  /// raw English error is not useful to the user, so show the hint instead.
  bool _isPrivilegeError(String? text) {
    if (text == null || text.isEmpty) return false;
    final value = text.toLowerCase();
    return value.contains('required privilege') ||
        value.contains('privilege is not held') ||
        value.contains('access is denied') ||
        value.contains('access denied') ||
        value.contains('отказано в доступе') ||
        value.contains('недостаточно прав');
  }

  String _nameFromUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return _l.defaultProfileName;
    if (uri.fragment.isNotEmpty) {
      try {
        return Uri.decodeComponent(uri.fragment);
      } catch (_) {}
    }
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (parts.isNotEmpty) {
      final last = parts.last;
      return last.replaceFirst(
        RegExp(r'\.(json|yaml|yml|txt)$', caseSensitive: false),
        '',
      );
    }
    return uri.host.isEmpty ? _l.defaultProfileName : uri.host;
  }

  String _nameFromContent(String content) {
    final line = content
        .split(RegExp(r'\r?\n'))
        .map((part) => part.trim())
        .firstWhere((part) => part.isNotEmpty, orElse: () => '');
    final uri = Uri.tryParse(line);
    if (uri != null && uri.hasFragment && uri.fragment.isNotEmpty) {
      try {
        return Uri.decodeComponent(uri.fragment.split(' -> ').first);
      } catch (_) {}
    }
    return _l.defaultKeyName;
  }

  String _uniqueName(String base) {
    final cleaned = base.trim().isEmpty ? _l.defaultProfileName : base.trim();
    final taken = store.profiles.map((profile) => profile.name).toSet();
    if (!taken.contains(cleaned)) return cleaned;
    var index = 2;
    while (taken.contains('$cleaned ($index)')) {
      index++;
    }
    return '$cleaned ($index)';
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:window_manager/window_manager.dart';

import 'app_controller.dart';
import 'app_paths.dart';
import 'android/android_bridge.dart';
import 'android/background_session.dart';
import 'android/battery_prompt.dart';
import 'l10n.dart';
import 'tray_service.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'windows_autostart.dart';
import 'windows_elevation.dart';

// Kept open for the whole process: closing it would release the single-instance lock.
// ignore: unused_element
RandomAccessFile? _instanceLock;
// ignore: unused_element
ServerSocket? _instanceServer;

/// Method channel implemented in the Windows runner (`flutter_window.cpp`).
/// The runner sends `resume` after the machine wakes from sleep.
const MethodChannel _powerChannel = MethodChannel('ma_proxy/power');

/// Headless entrypoint started by `MaVpnService` when Android's Always-on VPN
/// launches the service without the UI (boot / network change).  Must stay a
/// top-level function with this exact name: the Kotlin side looks it up in the
/// AOT snapshot (`DartEntrypoint(..., "backgroundMain")`).
@pragma('vm:entry-point')
void backgroundMain() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(runBackgroundSession());
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isAndroid) {
    await _runAndroid();
    return;
  }
  final paths = await AppPaths.resolve();
  final autostart = args.contains('--autostart');
  final autostartDirect = args.contains('--autostart-direct');

  // If MA Proxy is already running (for example, the autostart instance is
  // hidden in the tray), a manual launch restores its window.  An autostart
  // launch (the logon task and the Startup launcher can both fire) exits
  // quietly instead of popping the window open.
  if (await _notifyExistingInstance(paths, show: !autostart)) {
    exit(0);
  }

  // The exe manifest is asInvoker so Task Manager's Startup list can show
  // MAProxy.exe's own name and icon (it displays the shortcut target, not the
  // .lnk). An autostart shortcut therefore starts non-elevated and delegates to
  // the existing elevated Task Scheduler task. The fallback shortcut uses
  // --autostart-direct and self-elevates below.
  final elevated = WindowsElevation.isElevated();
  if (autostart && !autostartDirect && !elevated) {
    final triggered = await WindowsAutostart.runScheduledTask();
    if (triggered) exit(0);
    // The task may already be running from its logon trigger; give it a moment
    // before falling back to a UAC relaunch.
    for (var attempt = 0; attempt < 10; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      if (await _notifyExistingInstance(paths, show: false)) exit(0);
    }
  }

  // A manual launch (or the task-less fallback) requests administrator rights
  // through ShellExecute "runas" once. Only try once: a restricted environment
  // can start even the elevated copy with the same restricted token.
  const elevationFlag = '--elevation-attempted';
  if (!elevated && !args.contains(elevationFlag)) {
    final launched = await WindowsElevation.relaunchElevated([
      ...args,
      elevationFlag,
    ]);
    if (launched) exit(0);
  }

  final lock = await _acquireSingleInstance(paths);
  if (lock == null) {
    if (autostart) exit(0);
    // The first instance may still be setting up its window (especially when
    // started at logon).  Retry briefly so a manual launch during that moment
    // still restores the window.
    for (var attempt = 0; attempt < 15; attempt++) {
      if (await _notifyExistingInstance(paths, show: true)) exit(0);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    exit(1);
  }
  _instanceLock = lock;

  final controller = AppController(paths);
  await controller.init();

  final host = _AppHost(controller: controller, autostart: autostart);
  await host.init();
  _powerChannel.setMethodCallHandler((call) async {
    if (call.method == 'resume') {
      unawaited(controller.handleSystemResume());
    }
    return null;
  });

  runApp(MaProxyApp(controller: controller, uiActive: host.uiActive));
  await _startInstanceServer(paths, host.showWindow);
  host.afterStart();
  if (autostart) {
    unawaited(controller.autoConnectAfterWindowsLogon());
  }
}

/// Android entrypoint: no window manager, tray, single-instance lock or elevation.
/// The in-process core and the foreground VpnService are driven by
/// [AndroidCoreEngine]; the battery-optimization prompt is shown once after the
/// first frame; events from the VPN service (notification Disconnect / system
/// revoke) become a normal disconnect so the UI settles instead of auto-recovering.
Future<void> _runAndroid() async {
  final paths = await AppPaths.forAndroid();
  var vpnWasRunning = false;
  try {
    vpnWasRunning = await AndroidBridge.isVpnRunning();
  } catch (_) {}
  final controller = AppController(paths);
  await controller.init();
  // If the foreground service + tail of the core are still alive from a
  // previous Flutter engine (the activity was recreated / destroyed while the
  // VPN kept running), adopt that connection instead of tearing it down.
  // This is what keeps the tunnel continuous across activity restarts.
  var adopted = false;
  if (vpnWasRunning) {
    adopted = await controller.tryAdoptRunningVpn();
    if (!adopted) {
      // A stale service without a reachable core: clean it up; the desired
      // flag below immediately reconnects with a fresh core.
      try {
        await AndroidBridge.stopVpn();
        await AndroidBridge.closeCore();
      } catch (_) {}
    }
  }
  final navigatorKey = GlobalKey<NavigatorState>();
  AndroidBridge.events.listen((event) {
    final name = event['event'];
    if (name == 'vpnStopped') {
      // Notification "Disconnect" or the system revoking VPN consent: settle the
      // UI to disconnected and shut the core down cleanly (no auto-recovery).
      unawaited(controller.disconnect());
    } else if (name == 'alwaysOnStart') {
      // The system started our service for Always-on VPN while the UI session
      // was already alive; bring the connection up from here.
      final hasNodes = controller.activeProfiles.any(
        (profile) =>
            profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
      );
      if (hasNodes && controller.status == VpnStatus.disconnected) {
        unawaited(controller.connect());
      }
    }
  });
  final uiActive = ValueNotifier<bool>(true);
  runApp(
    MaProxyApp(
      controller: controller,
      uiActive: uiActive,
      navigatorKey: navigatorKey,
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    // The Navigator's own context has no Navigator ancestor for showDialog; its
    // Overlay's context does (standard navigatorKey.currentState.overlay.context).
    final context = navigatorKey.currentState?.overlay?.context;
    if (context != null) {
      // First-launch prompt (RU/EN) to exempt MA Proxy from battery optimization;
      // Android may otherwise stop the background process and drop the VPN.
      unawaited(
        maybeShowBatteryOptimizationPrompt(
          context,
          language: controller.settings.language,
        ),
      );
    }
    if (adopted) return;
    // The OS killed the process (or the foreground service) while the user
    // still wanted the VPN connected: bring it back automatically when the app
    // is opened again.
    try {
      final desired = await AndroidBridge.getDesiredConnected();
      final hasNodes = controller.activeProfiles.any(
        (profile) =>
            profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
      );
      if ((desired || controller.androidAlwaysOnVpn) &&
          hasNodes &&
          controller.status == VpnStatus.disconnected) {
        unawaited(controller.connect());
      }
    } catch (_) {}
  });
}

Future<RandomAccessFile?> _acquireSingleInstance(AppPaths paths) async {
  RandomAccessFile? file;
  try {
    await paths.lockFile.parent.create(recursive: true);
    file = await paths.lockFile.open(mode: FileMode.write);
    await file.lock(FileLock.exclusive);
    return file;
  } catch (_) {
    try {
      await file?.close();
    } catch (_) {}
    return null;
  }
}

Future<bool> _notifyExistingInstance(AppPaths paths, {bool show = true}) async {
  final portFile = File(p.join(paths.dataDir.path, 'instance.port'));
  try {
    if (!await portFile.exists()) return false;
    final port = int.tryParse((await portFile.readAsString()).trim());
    if (port == null) return false;
    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      port,
      timeout: const Duration(milliseconds: 600),
    );
    if (show) {
      socket.write('show\n');
      await socket.flush();
    }
    await socket.close();
    return true;
  } catch (_) {
    return false;
  }
}

Future<void> _startInstanceServer(
  AppPaths paths,
  Future<void> Function() showWindow,
) async {
  try {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    _instanceServer = server;
    final portFile = File(p.join(paths.dataDir.path, 'instance.port'));
    await portFile.writeAsString('${server.port}');
    server.listen((socket) {
      socket.listen(
        (data) async {
          final text = utf8.decode(data, allowMalformed: true);
          if (text.contains('show')) {
            unawaited(showWindow());
          }
        },
        onDone: socket.destroy,
        onError: (Object _, StackTrace __) => socket.destroy(),
      );
    });
  } catch (_) {
    // A second instance may be unable to restore the window in this unusual
    // case, but the app itself must still start.
  }
}

/// Owns the main window and the tray icon.
///
/// Closing the window hides it in the tray; the tray menu can show it again,
/// connect/disconnect or quit.  When started with `--autostart` the runner
/// does not show the window at all, so the app comes up silently in the tray.
/// Animations are paused while the window is hidden/minimized/unfocused so the
/// tray-resident app stays light on CPU and memory.
class _AppHost with WindowListener {
  _AppHost({required this.controller, required this.autostart});

  final AppController controller;
  final bool autostart;
  final ValueNotifier<bool> uiActive = ValueNotifier<bool>(false);

  TrayService? _tray;
  bool _ready = false;
  bool _exiting = false;
  bool _shown = false;
  bool _minimized = false;
  bool _focused = false;

  void _updateActive() {
    final active = _ready && _shown && !_minimized && _focused && !_exiting;
    if (uiActive.value != active) uiActive.value = active;
  }

  Future<void> init() async {
    await windowManager.ensureInitialized();
    windowManager.addListener(this);
    await windowManager.setPreventClose(true);
    // The window is sized to fit the Home screen without inner scrolling:
    // 440 × 804 logical outer gives a 425 × 766 logical client, while the
    // compact Home layout needs ~762 logical including the bottom nav.
    // It is not stretched to the screen height; the user can resize it freely.
    const windowOptions = WindowOptions(
      size: Size(440, 804),
      minimumSize: Size(360, 580),
      center: true,
      title: 'MA Proxy',
      skipTaskbar: false,
    );
    await windowManager.waitUntilReadyToShow(windowOptions, () async {
      if (autostart) {
        await windowManager.setSkipTaskbar(true);
        await windowManager.hide();
        _shown = false;
        _minimized = false;
        _focused = false;
      } else {
        await windowManager.show();
        await windowManager.focus();
        _shown = true;
        _minimized = false;
        _focused = true;
      }
      _ready = true;
      _updateActive();
    });
    _tray = TrayService(controller, onShow: showWindow, onQuit: quit);
    await _tray!.init();
  }

  /// Called right after `runApp`, when the first frame is being scheduled.
  void afterStart() {
    if (!autostart) return;
    unawaited(_keepHidden());
  }

  Future<void> _keepHidden() async {
    // The native runner does not show the window for --autostart; this is a
    // second line of defence for the rare case when another shell shows it.
    for (var attempt = 0; attempt < 15; attempt++) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (_exiting || !_ready) continue;
      try {
        if (await windowManager.isVisible()) {
          await windowManager.setSkipTaskbar(true);
          await windowManager.hide();
          _shown = false;
          _updateActive();
        }
      } catch (_) {}
    }
  }

  Future<void> showWindow() async {
    if (_exiting) return;
    try {
      await windowManager.setSkipTaskbar(false);
      await windowManager.show();
      await windowManager.restore();
      await windowManager.focus();
      _shown = true;
      _minimized = false;
      _focused = true;
    } catch (_) {
      // Even if one of the window-manager calls failed, the window may well
      // be visible now; keep the UI animations running.
      _shown = true;
      _minimized = false;
    }
    _updateActive();
  }

  Future<void> hideToTray() async {
    try {
      await windowManager.hide();
      await windowManager.setSkipTaskbar(true);
    } catch (_) {}
    _shown = false;
    _minimized = false;
    _updateActive();
  }

  Future<void> quit() async {
    if (_exiting) return;
    _exiting = true;
    _updateActive();
    // Hard safety net: tray "Quit" must always terminate the app even if a
    // platform call stalls.
    final fallback = Timer(const Duration(seconds: 15), () => exit(0));
    try {
      await controller.shutdown().timeout(const Duration(seconds: 10));
    } catch (_) {}
    try {
      await _tray?.dispose().timeout(const Duration(seconds: 3));
    } catch (_) {}
    try {
      await windowManager
          .setPreventClose(false)
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      // Close the window the normal way (same path as the title-bar X): the
      // runner destroys the window, tears the engine down and terminates the
      // process.  destroy()/exit() raced the engine teardown and crashed.
      await windowManager.close().timeout(const Duration(seconds: 3));
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    fallback.cancel();
    // If the runner did not terminate the process after close(), force it.
    exit(0);
  }

  @override
  void onWindowClose() {
    if (_exiting) return;
    // The user closed the window: keep the VPN running in the tray.
    unawaited(hideToTray());
  }

  @override
  void onWindowFocus() {
    _focused = true;
    _updateActive();
  }

  @override
  void onWindowBlur() {
    _focused = false;
    _updateActive();
  }

  @override
  void onWindowMinimize() {
    _minimized = true;
    _updateActive();
  }

  @override
  void onWindowRestore() {
    _minimized = false;
    _updateActive();
  }
}

class MaProxyApp extends StatefulWidget {
  const MaProxyApp({
    super.key,
    required this.controller,
    required this.uiActive,
    this.navigatorKey,
  });

  final AppController controller;
  final ValueListenable<bool> uiActive;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<MaProxyApp> createState() => _MaProxyAppState();
}

class _MaProxyAppState extends State<MaProxyApp> with WidgetsBindingObserver {
  late String _themeMode;
  late String _language;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeMode = widget.controller.settings.themeMode;
    _language = widget.controller.settings.language;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.handleAndroidResume());
    }
  }

  void _onControllerChanged() {
    final settings = widget.controller.settings;
    if (settings.themeMode != _themeMode || settings.language != _language) {
      setState(() {
        _themeMode = settings.themeMode;
        _language = settings.language;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = switch (_themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final l10n = L(languageFromCode(_language));
    return ValueListenableBuilder<bool>(
      valueListenable: widget.uiActive,
      builder: (context, active, _) {
        return MaterialApp(
          title: 'MA Proxy',
          debugShowCheckedModeBanner: false,
          navigatorKey: widget.navigatorKey,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          themeAnimationDuration: const Duration(milliseconds: 260),
          themeAnimationCurve: Curves.easeOutCubic,
          builder: (context, child) => AppLanguageScope(
            l10n: l10n,
            child: TickerMode(
              enabled: active,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
          home: AppShell(controller: widget.controller),
        );
      },
    );
  }
}

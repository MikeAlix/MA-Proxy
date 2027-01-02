import 'dart:async';
import 'dart:io';

import '../app_controller.dart';
import '../app_paths.dart';
import 'android_bridge.dart';

/// Headless session started by `MaVpnService` when Android's Always-on VPN
/// starts the service on its own (boot / network change) with no UI attached.
///
/// It brings up the in-process core and the tunnel exactly like a normal
/// connect.  When the user later opens the app, the UI engine adopts the
/// running core (see `AndroidCoreEngine.attachIfRunning`) and this headless
/// engine is destroyed without touching the tunnel.  Notification "Disconnect",
/// a system revoke or service destruction ends the session cleanly.
Future<void> runBackgroundSession() async {
  AppController? controller;
  var finishing = false;

  Future<void> finish({bool stopVpn = false}) async {
    if (finishing) return;
    finishing = true;
    await AndroidBridge.debugLog('finish(stopVpn=$stopVpn)');
    try {
      await controller?.disconnect();
    } catch (_) {}
    if (stopVpn) {
      // A service started by the system may still be alive even when no core
      // was started (for example no profile yet); stop it explicitly.
      try {
        await AndroidBridge.stopVpn();
      } catch (_) {}
    }
    try {
      if (controller == null || controller.engine.hasProcess) {
        await AndroidBridge.closeCore();
      }
    } catch (_) {}
    await AndroidBridge.finishBackgroundSession();
  }

  try {
    await AndroidBridge.debugLog('background session start');
    final base = await AndroidBridge.getFilesDir();
    await AndroidBridge.debugLog('filesDir=$base');
    if (base.isEmpty) {
      throw StateError('files dir unavailable');
    }
    // Same layout as AppPaths.forAndroid() (`<files>/portable_data`); derived
    // from the native files dir so the headless isolate needs no UI plugins.
    final paths = await AppPaths.forDirectory(Directory(base));
    await AndroidBridge.debugLog('dataDir=${paths.dataDir.path}');
    final c = AppController(paths, headlessSession: true);
    controller = c;
    await c.init();
    await AndroidBridge.debugLog(
      'init ok: profiles=${c.store.profiles.length} active=${c.activeProfiles.length}',
    );
    AndroidBridge.events.listen((event) {
      final name = event['event'];
      // A core crash is recovered by the controller's own watchdog; ending
      // the headless session here would disable app-level auto-reconnect.
      if (name == 'vpnStopped') {
        unawaited(finish());
      }
    });
    final hasNodes = c.activeProfiles.any(
      (profile) => profile.outbounds.isNotEmpty || profile.endpoints.isNotEmpty,
    );
    if (!hasNodes) {
      await AndroidBridge.debugLog('no active nodes; stopping always-on service');
      await finish(stopVpn: true);
      return;
    }
    await AndroidBridge.debugLog('connecting headless session...');
    // After a reboot / app update the network may not be ready yet. Retry a
    // few times before giving up on the app-level start.
    for (var attempt = 0; attempt < 8 && !finishing; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(
          Duration(seconds: attempt < 4 ? 3 : 10),
        );
        if (finishing) return;
      }
      try {
        await c.connect();
        if (c.status == VpnStatus.connected) break;
      } catch (error) {
        await AndroidBridge.debugLog(
          'headless connect attempt ${attempt + 1} failed: $error',
        );
      }
    }
    if (c.status != VpnStatus.connected && !finishing) {
      await AndroidBridge.debugLog(
        'headless connect failed after retries; stopping session',
      );
      await finish(stopVpn: true);
      return;
    }
    await AndroidBridge.debugLog('headless session connected: ${c.status}');
  } catch (error, stack) {
    final head = stack.toString().split('\n').take(4).join(' | ');
    await AndroidBridge.debugLog('background session error: $error; $head');
    await finish(stopVpn: true);
  }
}

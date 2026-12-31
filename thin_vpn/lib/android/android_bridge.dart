import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// One launchable app returned by the Android bridge (per-app allowlist picker).
class AndroidAppInfo {
  const AndroidAppInfo({required this.package, required this.label});

  final String package;
  final String label;
}

/// A failure reported by the native MA Proxy Android bridge, with a stable `code`
/// (`vpn_permission_denied`, `vpn_timeout`, `core_setup`, ...).
class AndroidBridgeException implements Exception {
  AndroidBridgeException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message.isEmpty ? code : '$code: $message';
}

/// Dart side of the native MA Proxy Android bridge
/// (`android/app/src/main/kotlin/com/maproxy/app/MaProxyPlugin.kt`).
///
/// Only used on Android (`Platform.isAndroid`); importing this file is harmless on
/// Windows because no channel is invoked there.
class AndroidBridge {
  AndroidBridge._();

  static const MethodChannel _method = MethodChannel('com.maproxy.app/method');
  static const EventChannel _eventChannel = EventChannel(
    'com.maproxy.app/events',
  );

  static Stream<Map<String, dynamic>>? _events;

  /// Native events: `{event: "vpnStopped", reason: "user"|"revoked"|"error"}` and
  /// `{event: "coreStopped", message: "..."}`.
  static Stream<Map<String, dynamic>> get events {
    return _events ??= _eventChannel
        .receiveBroadcastStream()
        .map((event) => Map<String, dynamic>.from(event as Map))
        .asBroadcastStream();
  }

  /// Starts the in-process core on `127.0.0.1:[grpcPort]` through the
  /// `MaCoreHost` selected in `MaCoreRuntime` (currently Hiddify).
  static Future<void> setup({
    required Directory baseDir,
    required Directory workingDir,
    required Directory tempDir,
    required int grpcPort,
    bool debug = false,
  }) async {
    await _invoke<String>('setup', {
      'baseDir': baseDir.path,
      'workingDir': workingDir.path,
      'tempDir': tempDir.path,
      'grpcPort': grpcPort,
      'debug': debug,
    });
  }

  /// Stops the core and removes its gRPC server (`Mobile.close(3)`).
  static Future<void> closeCore() async {
    await _invoke<bool>('closeCore').timeout(const Duration(seconds: 10));
  }

  /// Requests VPN consent (if needed) and starts [MaVpnService] as a foreground service.
  /// Returns true once the service is foregrounded and ready to open the TUN. Throws
  /// [AndroidBridgeException] with a stable code when consent is denied, the dialog is
  /// not answered in time, or the service cannot start.
  static Future<bool> startVpn({
    required bool perAppEnabled,
    required String perAppMode,
    required List<String> perAppPackages,
    required String language,
  }) async {
    try {
      // Keep this timeout above the native consent timeout (180 s in
      // MaProxyPlugin).  A 25 s limit here used to cancel the connect while
      // the user was still reading the system VPN consent dialog, even though
      // the native side was still waiting for the answer.
      final result = await _method
          .invokeMethod<bool>('startVpn', {
            'perAppEnabled': perAppEnabled,
            'perAppMode': perAppMode,
            'perAppPackages': perAppPackages,
            'lang': language,
          })
          .timeout(const Duration(seconds: 200));
      return result ?? false;
    } on PlatformException catch (e) {
      throw AndroidBridgeException(e.code, e.message ?? '');
    } on TimeoutException {
      throw AndroidBridgeException(
        'vpn_timeout',
        'VPN consent was not answered in time',
      );
    } on MissingPluginException catch (e) {
      throw AndroidBridgeException('no_native', e.message ?? '');
    }
  }

  /// Stops the foreground VPN service (releases the TUN). The engine closes the core
  /// separately through [closeCore].
  static Future<void> stopVpn() async {
    await _invoke<bool>('stopVpn').timeout(const Duration(seconds: 6));
  }

  /// Whether the foreground VPN service is currently running (for example an
  /// orphaned tunnel left behind after the task was swiped away).
  static Future<bool> isVpnRunning() async {
    try {
      return await _invoke<bool>('isVpnRunning') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Current Android transport: `cellular`, `wifi`, `ethernet`, `vpn`,
  /// `other` or `none`. When a VPN is active, the native side resolves the
  /// underlying transport so the mobile profile follows mobile data.
  static Future<String> getNetworkType() async {
    try {
      return await _invoke<String>('getNetworkType') ?? 'other';
    } catch (_) {
      return 'other';
    }
  }

  /// Stores the per-app allowlist consumed by `MaVpnService.openTun`.
  static Future<void> setPerApp({
    required bool enabled,
    required String mode,
    required List<String> packages,
  }) async {
    await _invoke<bool>('setPerApp', {
      'perAppEnabled': enabled,
      'perAppMode': mode,
      'perAppPackages': packages,
    });
  }

  /// Launcher apps for the per-app allowlist picker.
  static Future<List<AndroidAppInfo>> listApps() async {
    final raw = await _invoke<List<dynamic>>('listApps')
        .timeout(const Duration(seconds: 15));
    final apps = <AndroidAppInfo>[];
    for (final item in raw ?? const []) {
      if (item is! Map) continue;
      final package = item['package']?.toString() ?? '';
      if (package.isEmpty) continue;
      final label = item['label']?.toString() ?? package;
      apps.add(AndroidAppInfo(package: package, label: label));
    }
    return apps;
  }

  // ------------------------------------------------------------------ background reliability

  /// Whether notifications are allowed for MA Proxy.  The persistent
  /// foreground notification is what tells Android/realme UI that the VPN is
  /// an active foreground service and must not be stopped in the background.
  static Future<bool> areNotificationsEnabled() async {
    try {
      return await _invoke<bool>('areNotificationsEnabled') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> openNotificationSettings() async {
    try {
      return await _invoke<bool>('openNotificationSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// System app-info page (realme UI: Battery → allow background activity,
  /// Auto-start, etc.).
  static Future<bool> openAppDetailsSettings() async {
    try {
      return await _invoke<bool>('openAppDetailsSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// OEM background-activity / auto-start manager when the ROM exposes one
  /// (Xiaomi MIUI/HyperOS, realme/OPPO/OnePlus, vivo, Huawei/Honor, Samsung
  /// battery), falling back to the app's system details page.
  static Future<bool> openAutoStartSettings() async {
    try {
      return await _invoke<bool>('openAutoStartSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether Android's system "Always-on VPN" is enabled for MA Proxy
  /// (`Settings.Secure.always_on_vpn_app`).  When enabled the OS starts
  /// MaVpnService on boot/network changes; a headless Flutter session then
  /// brings up the core and the tunnel without the UI.
  static Future<bool> isAlwaysOnVpnEnabled() async {
    try {
      return await _invoke<bool>('isAlwaysOnVpnEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system VPN settings, where MA Proxy can be marked Always-on.
  static Future<bool> openVpnSettings() async {
    try {
      return await _invoke<bool>('openVpnSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens an external http(s) URL in the system browser.
  static Future<bool> openUrl(String url) async {
    try {
      return await _invoke<bool>('openUrl', url) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Shows a local system notification for the daily background health check.
  static Future<bool> showBackgroundCheckNotification({
    required String title,
    required String body,
  }) async {
    try {
      return await _invoke<bool>('showBackgroundCheckNotification', {
            'title': title,
            'body': body,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Starts an Android DownloadManager download for a private APK update.
  static Future<bool> downloadUpdate({
    required String url,
    required String fileName,
    required String title,
  }) async {
    try {
      return await _invoke<bool>('downloadUpdate', {
            'url': url,
            'fileName': fileName,
            'title': title,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Absolute app-private files directory (`/data/user/0/com.maproxy.app/files`),
  /// used by the headless always-on session to resolve the `portable_data`
  /// layout without relying on UI plugins.
  static Future<String> getFilesDir() async {
    try {
      return await _invoke<String>('getFilesDir') ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Tells native that the UI session has attached to the running core; the
  /// headless always-on engine (if any) is then shut down without touching the
  /// core or the tunnel.
  static Future<bool> claimForegroundSession() async {
    try {
      return await _invoke<bool>('claimForegroundSession') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ends the headless always-on session once its tunnel/core is shut down.
  static Future<bool> finishBackgroundSession() async {
    try {
      return await _invoke<bool>('finishBackgroundSession') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Writes a line to the native logcat under the MaProxyPlugin tag; used by
  /// the headless always-on session, whose stdout is not visible in release.
  static Future<void> debugLog(String message) async {
    try {
      await _invoke<bool>('debugLog', message);
    } catch (_) {}
  }

  /// Persisted "the user wants the VPN connected" intent (survives process
  /// death so the app can reconnect automatically when reopened).
  static Future<void> setDesiredConnected(bool value) async {
    try {
      await _invoke<bool>('setDesiredConnected', value);
    } catch (_) {}
  }

  static Future<bool> getDesiredConnected() async {
    try {
      return await _invoke<bool>('getDesiredConnected') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Port of the running in-process core gRPC server (0 when none), used to
  /// re-attach a recreated Flutter engine without dropping the tunnel.
  static Future<int> getGrpcPort() async {
    try {
      return await _invoke<int>('getGrpcPort') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ------------------------------------------------------------------ battery optimization

  static Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      return await _invoke<bool>('isIgnoringBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system dialog `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` for MA Proxy.
  /// Returns true when a system screen was opened (the user still has to confirm there).
  static Future<bool> requestIgnoreBatteryOptimizations() async {
    try {
      return await _invoke<bool>('requestIgnoreBatteryOptimizations') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openBatteryOptimizationSettings() async {
    try {
      return await _invoke<bool>('openBatteryOptimizationSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether the first-launch battery-optimization prompt was already shown (stored
  /// natively in SharedPreferences so it survives settings resets).
  static Future<bool> getBatteryPromptShown() async {
    try {
      return await _invoke<bool>('getBatteryPromptShown') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBatteryPromptShown(bool shown) async {
    try {
      await _invoke<bool>('setBatteryPromptShown', shown);
    } catch (_) {}
  }

  // ------------------------------------------------------------------ helpers

  static Future<T?> _invoke<T>(String method, [dynamic arguments]) async {
    try {
      return await _method.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw AndroidBridgeException(e.code, e.message ?? '');
    } on MissingPluginException catch (e) {
      throw AndroidBridgeException('no_native', e.message ?? '');
    }
  }
}

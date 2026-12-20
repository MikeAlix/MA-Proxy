import 'android_bridge.dart';

/// Cache of Android launcher apps for the per-app allowlist picker and tiles.
///
/// The native side returns `[{package, label}]` from PackageManager; the list is
/// cached for the session and can be refreshed explicitly.
class AndroidApps {
  AndroidApps._();

  static List<AndroidAppInfo>? _cache;
  static Map<String, String>? _byPackage;

  static Future<List<AndroidAppInfo>> load({bool refresh = false}) async {
    final cached = _cache;
    if (!refresh && cached != null) return cached;
    final apps = await AndroidBridge.listApps();
    _cache = apps;
    _byPackage = {for (final app in apps) app.package: app.label};
    return apps;
  }

  /// Best-effort label for a package from the cached list; falls back to the
  /// package name before the list has loaded or if the app was uninstalled.
  static String labelFor(String package) => _byPackage?[package] ?? package;
}

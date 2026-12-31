import 'dart:convert';
import 'dart:io';

import 'android/android_bridge.dart';

const kLatestReleaseApiUrl =
    'https://api.github.com/repos/MikeAlix/MA-Proxy/releases/latest';
const kReleasePageUrl =
    'https://github.com/MikeAlix/MA-Proxy/releases/latest';
const kUpdateCheckInterval = Duration(days: 7);
const kPrivateUpdateManifestUrl =
    'https://ma.web-zapravka.ru/hbs83w83f9fdow8fhjwof/ma_proxy/apk/latest.json';

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.htmlUrl,
    this.name = '',
    this.build,
    this.sha256 = '',
    this.isPrivateUpdate = false,
  });

  final String version;
  final String tagName;
  final String htmlUrl;
  final String name;
  final int? build;
  final String sha256;
  final bool isPrivateUpdate;
}

String normalizeVersionTag(String tag) =>
    tag.trim().replaceFirst(RegExp(r'^[vV]'), '');

List<int> _versionParts(String value) {
  final core = normalizeVersionTag(value).split(RegExp(r'[+-]')).first;
  final parts = core.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  while (parts.length < 3) {
    parts.add(0);
  }
  return parts;
}

/// Positive when [a] is newer than [b], zero when equal, negative when older.
int compareVersions(String a, String b) {
  final pa = _versionParts(a);
  final pb = _versionParts(b);
  final length = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < length; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x > y ? 1 : -1;
  }
  return 0;
}

bool isNewerVersion(String latest, String current) =>
    compareVersions(latest, current) > 0;

/// A private update may keep the version but raise the build number.
bool isNewerUpdate({
  required String latestVersion,
  required int? latestBuild,
  required String currentVersion,
  required int currentBuild,
}) {
  final versionComparison = compareVersions(latestVersion, currentVersion);
  if (versionComparison != 0) return versionComparison > 0;
  return latestBuild != null && latestBuild > currentBuild;
}

UpdateInfo? parseLatestRelease(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    final tag = decoded['tag_name']?.toString() ?? '';
    final url = decoded['html_url']?.toString() ?? '';
    final version = normalizeVersionTag(tag);
    if (version.isEmpty || url.isEmpty) return null;
    return UpdateInfo(
      version: version,
      tagName: tag,
      htmlUrl: url,
      name: decoded['name']?.toString() ?? '',
    );
  } catch (_) {
    return null;
  }
}

/// Parses the private update manifest served next to the APK/ZIP:
///
/// ```json
/// {"version":"1.8.10","build":35,
///  "android":{"url":"https://...apk","sha256":"..."},
///  "windows":{"url":"https://...zip","sha256":"..."}}
/// ```
///
/// A flat `url`/`sha256` pair is accepted as a fallback for either platform.
UpdateInfo? parsePrivateManifest(String body, {required bool android}) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is! Map) return null;
    final version = normalizeVersionTag(
      decoded['version']?.toString() ?? '',
    );
    if (version.isEmpty) return null;
    final platform = decoded[android ? 'android' : 'windows'];
    final platformMap = platform is Map ? platform : null;
    final url =
        (platformMap?['url'] ?? decoded['url'])?.toString().trim() ?? '';
    if (url.isEmpty) return null;
    final sha =
        (platformMap?['sha256'] ?? decoded['sha256'])?.toString().trim() ?? '';
    final buildRaw = decoded['build'];
    final build = buildRaw is int
        ? buildRaw
        : int.tryParse(buildRaw?.toString() ?? '');
    return UpdateInfo(
      version: version,
      tagName: version,
      htmlUrl: url,
      name: decoded['notes']?.toString() ?? '',
      build: build,
      sha256: sha,
      isPrivateUpdate: true,
    );
  } catch (_) {
    return null;
  }
}

Future<bool> openExternalUrl(String url) async {
  try {
    if (Platform.isAndroid) {
      return await AndroidBridge.openUrl(url);
    }
    if (Platform.isWindows) {
      await Process.start(
        'rundll32',
        ['url.dll,FileProtocolHandler', url],
        mode: ProcessStartMode.detached,
      );
      return true;
    }
  } catch (_) {
    // Opening the browser is best-effort.
  }
  return false;
}

/// Downloads a private APK through Android DownloadManager, which saves it
/// with the right filename/type even when the server returns text/plain.
/// Other platforms (and a DownloadManager failure) fall back to the browser.
Future<bool> startUpdateDownload(UpdateInfo info) async {
  if (Platform.isAndroid && info.isPrivateUpdate) {
    final segments = Uri.tryParse(info.htmlUrl)?.pathSegments ?? const [];
    final fileName = segments.isEmpty
        ? 'MA-Proxy-Private-update.apk'
        : Uri.decodeComponent(segments.last);
    final ok = await AndroidBridge.downloadUpdate(
      url: info.htmlUrl,
      fileName: fileName,
      title: 'MA Proxy Private ${info.version}',
    );
    if (ok) return true;
  }
  return openExternalUrl(info.htmlUrl);
}

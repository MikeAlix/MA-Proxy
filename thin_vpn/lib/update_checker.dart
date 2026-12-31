import 'dart:convert';
import 'dart:io';

import 'android/android_bridge.dart';

const kLatestReleaseApiUrl =
    'https://api.github.com/repos/MikeAlix/MA-Proxy/releases/latest';
const kReleasePageUrl =
    'https://github.com/MikeAlix/MA-Proxy/releases/latest';
const kUpdateCheckInterval = Duration(days: 7);

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.tagName,
    required this.htmlUrl,
    this.name = '',
  });

  final String version;
  final String tagName;
  final String htmlUrl;
  final String name;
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

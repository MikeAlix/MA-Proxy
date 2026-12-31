import 'package:flutter_test/flutter_test.dart';
import 'package:thin_vpn/update_checker.dart';

void main() {
  test('version tags are normalized and compared numerically', () {
    expect(normalizeVersionTag('v1.8.5'), '1.8.5');
    expect(normalizeVersionTag('V1.10.0'), '1.10.0');
    expect(compareVersions('1.8.5', '1.8.4'), greaterThan(0));
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('1.8.5', '1.8.5'), 0);
    expect(compareVersions('1.8.4', '1.8.5'), lessThan(0));
    expect(isNewerVersion('v1.8.5', '1.8.4'), isTrue);
    expect(isNewerVersion('v1.8.4', '1.8.4'), isFalse);
  });

  test('latest release JSON is parsed and bad input is ignored', () {
    final info = parseLatestRelease(
      '{"tag_name":"v1.8.5","html_url":"https://github.com/MikeAlix/MA-Proxy/releases/tag/v1.8.5","name":"MA Proxy 1.8.5"}',
    );
    expect(info, isNotNull);
    expect(info!.version, '1.8.5');
    expect(info.tagName, 'v1.8.5');
    expect(info.htmlUrl, contains('/releases/tag/v1.8.5'));
    expect(parseLatestRelease('not json'), isNull);
    expect(parseLatestRelease('{"tag_name":""}'), isNull);
  });

  test('private manifest selects the platform URL and compares builds', () {
    const body = '''
{
  "version": "1.8.10",
  "build": 35,
  "android": {
    "url": "https://example.test/MA-Proxy-Private-android-1.8.10-arm64.apk",
    "sha256": "abc123"
  },
  "windows": {
    "url": "https://example.test/MA-Proxy-Private-portable-win64.zip",
    "sha256": "def456"
  }
}''';
    final android = parsePrivateManifest(body, android: true);
    expect(android, isNotNull);
    expect(android!.version, '1.8.10');
    expect(android.build, 35);
    expect(android.isPrivateUpdate, isTrue);
    expect(android.sha256, 'abc123');
    expect(android.htmlUrl, endsWith('1.8.10-arm64.apk'));
    final windows = parsePrivateManifest(body, android: false);
    expect(windows?.htmlUrl, endsWith('portable-win64.zip'));
    expect(windows?.sha256, 'def456');
    expect(
      isNewerUpdate(
        latestVersion: '1.8.10',
        latestBuild: 35,
        currentVersion: '1.8.9',
        currentBuild: 34,
      ),
      isTrue,
    );
    expect(
      isNewerUpdate(
        latestVersion: '1.8.10',
        latestBuild: 35,
        currentVersion: '1.8.10',
        currentBuild: 35,
      ),
      isFalse,
    );
    expect(
      isNewerUpdate(
        latestVersion: '1.8.10',
        latestBuild: 36,
        currentVersion: '1.8.10',
        currentBuild: 35,
      ),
      isTrue,
    );
    expect(parsePrivateManifest('not json', android: true), isNull);
    expect(
      parsePrivateManifest('{"version":"1.8.10","android":{}}', android: true),
      isNull,
    );
  });
}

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
}

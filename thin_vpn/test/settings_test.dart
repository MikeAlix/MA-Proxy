import 'package:flutter_test/flutter_test.dart';
import 'package:thin_vpn/hiddify_settings.dart';
import 'package:thin_vpn/models.dart';

void main() {
  test('defaults: RU direct, auto-select on, Russian UI', () {
    final settings = AppSettings();
    expect(settings.autoSelect, isTrue);
    expect(settings.domainMode, 'ruDirect');
    expect(settings.language, 'ru');
    expect(settings.autoStart, isTrue);
    expect(settings.autoUpdateMinutes, 60);
    expect(settings.autoUpdateEnabled, isTrue);
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"region":"ru"'));
    expect(json, isNot(contains('"route-rule"')));
    expect(json, contains('"default-proxy":"lowest"'));
  });

  test('all domains through proxy drops the RU region rules', () {
    final settings = AppSettings(domainMode: 'allProxy');
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"region":"other"'));
    expect(json, isNot(contains('"route-rule"')));
  });

  test('per-app with all domains through proxy keeps the allowlist but not RU direct', () {
    final settings = AppSettings(
      perAppEnabled: true,
      perAppPaths: [r'C:\Program Files\Google\Chrome\Application\chrome.exe'],
      domainMode: 'allProxy',
    );
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"region":"other"'));
    expect(json, contains('"route-rule"'));
    expect(json, contains('per-app-proxy'));
    expect(json, isNot(contains('ru-direct')));
    expect(json, contains('other-tcp-direct'));
  });

  test('per-app mode produces catch-all direct rules with RU direct', () {
    final settings = AppSettings(
      perAppEnabled: true,
      perAppPaths: [r'C:\Program Files\Google\Chrome\Application\chrome.exe'],
    );
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"region":"other"'));
    expect(json, contains('"route-rule"'));
    expect(json, contains('process_path'));
    expect(json, contains('ru-direct'));
  });

  test('settings round-trip keeps the new options and falls back on bad values', () {
    final original = AppSettings(
      autoSelect: false,
      domainMode: 'allProxy',
      language: 'en',
      themeMode: 'dark',
      autoUpdateMinutes: 180,
    );
    final restored = AppSettings.fromJson(original.toJson());
    expect(restored.autoSelect, isFalse);
    expect(restored.domainMode, 'allProxy');
    expect(restored.language, 'en');
    expect(restored.themeMode, 'dark');
    expect(restored.autoUpdateMinutes, 180);

    final old = AppSettings.fromJson({'themeMode': 'light'});
    expect(old.autoSelect, isTrue);
    expect(old.domainMode, 'ruDirect');
    expect(old.language, 'ru');
    expect(old.autoUpdateMinutes, 60);

    final bad = AppSettings.fromJson({
      'autoSelect': false,
      'domainMode': 'everything',
      'language': 'de',
      'autoUpdateMinutes': 17,
    });
    expect(bad.domainMode, 'ruDirect');
    expect(bad.language, 'ru');
    expect(bad.autoSelect, isFalse);
    expect(bad.autoUpdateMinutes, 60);

    expect(AppSettings.fromJson({'autoUpdateMinutes': 0}).autoUpdateEnabled, isFalse);
    expect(AppSettings.fromJson({'autoUpdateMinutes': 1440}).autoUpdateMinutes, 1440);
  });

  test('merged profile prefixes tags uniquely', () {
    final profile = VpnProfile(
      id: 'a1',
      name: 'Test',
      kind: ProfileKind.clipboard,
      active: true,
      rawContent: '',
      outbounds: [
        {'type': 'vless', 'tag': 'node'},
      ],
      endpoints: const [],
    );
    final config = buildMergedProfileConfig([profile]);
    expect(config, contains('p a1'.replaceAll(' ', '')));
    expect(profile.nodes.single.protocol, 'VLESS');
  });
}

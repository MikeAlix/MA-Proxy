import 'package:flutter_test/flutter_test.dart';
import 'package:thin_vpn/auto_select_policy.dart';
import 'package:thin_vpn/core/core_contract.dart';
import 'package:thin_vpn/core/hiddify/hiddify_config.dart';
import 'package:thin_vpn/core/hiddify/hiddify_settings.dart';
import 'package:thin_vpn/models.dart';
import 'package:thin_vpn/settings.dart';
import 'package:thin_vpn/startup_policy.dart';

void main() {
  test('defaults: RU direct, auto-select on, Russian UI', () {
    final settings = AppSettings();
    expect(settings.autoSelect, isTrue);
    expect(settings.domainMode, 'ruDirect');
    expect(settings.language, 'ru');
    expect(settings.autoStart, isTrue);
    expect(settings.autoUpdateMinutes, 60);
    expect(settings.autoUpdateEnabled, isTrue);
    expect(settings.selectedNodeTag, isNull);
    expect(settings.mobileProfile, isTrue);
    expect(settings.russianTestUrl, kDefaultRussianTestUrl);
    expect(settings.tlsFragment, isFalse);
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"region":"ru"'));
    expect(json, isNot(contains('"route-rule"')));
    expect(json, contains('"default-proxy":"lowest"'));
    expect(json, contains('"connection-test-url":"https://ya.ru/robots.txt"'));
    expect(
      json,
      contains('"connection-test-urls":["https://ya.ru/robots.txt"]'),
    );
    expect(json, isNot(contains('"tls-tricks"')));
    expect(urlTestIntervalSeconds(settings, android: false), 300);
    expect(urlTestIntervalSeconds(settings, android: true), 60);
    expect(
      urlTestIntervalSeconds(AppSettings(mobileProfile: false), android: true),
      300,
    );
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

  test(
    'settings round-trip keeps the new options and falls back on bad values',
    () {
      final original = AppSettings(
        autoSelect: false,
        domainMode: 'allProxy',
        language: 'en',
        themeMode: 'dark',
        autoUpdateMinutes: 180,
        selectedNodeTag: 'node-b',
      );
      final restored = AppSettings.fromJson(original.toJson());
      expect(restored.autoSelect, isFalse);
      expect(restored.domainMode, 'allProxy');
      expect(restored.language, 'en');
      expect(restored.themeMode, 'dark');
      expect(restored.autoUpdateMinutes, 180);
      expect(restored.selectedNodeTag, 'node-b');
      expect(restored.mobileProfile, isTrue);
      expect(restored.russianTestUrl, kDefaultRussianTestUrl);
      expect(restored.tlsFragment, isFalse);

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

      expect(
        AppSettings.fromJson({'autoUpdateMinutes': 0}).autoUpdateEnabled,
        isFalse,
      );
      expect(
        AppSettings.fromJson({'autoUpdateMinutes': 1440}).autoUpdateMinutes,
        1440,
      );
      expect(
        AppSettings.fromJson({'russianTestUrl': 'ftp://bad'}).normalizedTestUrl,
        kDefaultRussianTestUrl,
      );
      final resilient = AppSettings.fromJson({
        'mobileProfile': false,
        'russianTestUrl': 'https://example.ru/check',
        'tlsFragment': true,
      });
      expect(resilient.mobileProfile, isFalse);
      expect(resilient.russianTestUrl, 'https://example.ru/check');
      expect(resilient.tlsFragment, isTrue);
      final dpiJson = buildHiddifySettingsJson(resilient);
      expect(dpiJson, contains('"enable-fragment":true'));
      expect(dpiJson, contains('"mixed-sni-case":true'));
    },
  );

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

  test('WARP chain settings round-trip and produce the core JSON', () {
    final off = AppSettings();
    expect(off.warpChainEnabled, isFalse);
    expect(off.effectiveChainStatus, 'off');
    final offJson = buildHiddifySettingsJson(off);
    expect(offJson, contains('"chain-status":"off"'));
    expect(offJson, isNot(contains('"extra-security"')));
    expect(offJson, isNot(contains('"unblocker"')));

    final unblocker = AppSettings(
      warpChainEnabled: true,
      warpChainRole: 'unblocker',
      warpMode: 'warp_masque',
    );
    final restored = AppSettings.fromJson(unblocker.toJson());
    expect(restored.warpChainEnabled, isTrue);
    expect(restored.warpChainRole, 'unblocker');
    expect(restored.warpMode, 'warp_masque');
    final json = buildHiddifySettingsJson(unblocker);
    expect(json, contains('"chain-status":"unblocker"'));
    expect(json, contains('"unblocker":{"mode":"warp_masque"}'));
    expect(json, isNot(contains('"extra-security"')));

    final extra = AppSettings(
      warpChainEnabled: true,
      warpChainRole: 'extra_security',
      warpMode: 'warp_awg',
    );
    final extraJson = buildHiddifySettingsJson(extra);
    expect(extraJson, contains('"chain-status":"extra_security"'));
    expect(extraJson, contains('"extra-security":{"mode":"warp_awg"}'));
    expect(extraJson, isNot(contains('"unblocker"')));

    final bad = AppSettings.fromJson({
      'warpChainEnabled': true,
      'warpChainRole': 'unknown',
      'warpMode': 'unknown',
    });
    expect(bad.warpChainRole, 'unblocker');
    expect(bad.warpMode, 'warp_auto');
  });

  test('Xray-compatible parsing flag is saved and sent to Hiddify', () {
    expect(AppSettings().xrayCoreWhenPossible, isFalse);
    final enabled = AppSettings(xrayCoreWhenPossible: true);
    expect(AppSettings.fromJson(enabled.toJson()).xrayCoreWhenPossible, isTrue);
    expect(
      buildHiddifySettingsJson(enabled),
      contains('"use-xray-core-when-possible":true'),
    );
    expect(
      buildHiddifySettingsJson(AppSettings()),
      contains('"use-xray-core-when-possible":false'),
    );
  });

  test('extended TLS parameters are validated, saved and sent to Hiddify', () {
    final settings = AppSettings(
      tlsFragment: true,
      tlsFragmentSize: '20-80',
      tlsFragmentSleep: '10-40',
      tlsMixedSniCase: false,
      tlsPadding: true,
      tlsPaddingSize: '500-700',
      tlsSpoofEnabled: true,
      tlsSpoofSni: 'example.com',
      tlsSpoofMethod: 'fake-ttl',
      tlsSpoofTtl: 12,
    );
    final restored = AppSettings.fromJson(settings.toJson());
    expect(restored.tlsFragmentSize, '20-80');
    expect(restored.tlsFragmentSleep, '10-40');
    expect(restored.tlsMixedSniCase, isFalse);
    expect(restored.tlsPadding, isTrue);
    expect(restored.tlsPaddingSize, '500-700');
    expect(restored.tlsSpoofEnabled, isTrue);
    expect(restored.tlsSpoofSni, 'example.com');
    expect(restored.tlsSpoofMethod, 'fake-ttl');
    expect(restored.tlsSpoofTtl, 12);
    final json = buildHiddifySettingsJson(settings);
    expect(json, contains('"enable-fragment":true'));
    expect(json, contains('"fragment-size":"20-80"'));
    expect(json, contains('"fragment-sleep":"10-40"'));
    expect(json, contains('"mixed-sni-case":false'));
    expect(json, contains('"enable-padding":true'));
    expect(json, contains('"padding-size":"500-700"'));
    expect(json, contains('"spoof-sni":"example.com"'));
    expect(json, contains('"spoof-method":"fake-ttl"'));
    expect(json, contains('"spoof-ttl":12'));

    // Defaults keep the old behavior: no tls-tricks block until a trick is on.
    final defaults = buildHiddifySettingsJson(AppSettings());
    expect(defaults, isNot(contains('"tls-tricks"')));
    expect(defaults, isNot(contains('"enable-fragment"')));

    expect(normalizeRange('10-100', 'x', max: 60000), '10-100');
    expect(normalizeRange('5', 'x', max: 60000), '5');
    expect(normalizeRange('100-10', 'x', max: 60000), 'x');
    expect(normalizeRange('abc', 'x', max: 60000), 'x');
    expect(normalizeRange('1-20000', 'x', max: 16000), 'x');
    final bad = AppSettings.fromJson({
      'tlsFragmentSize': '100-10',
      'tlsFragmentSleep': 'abc',
      'tlsPaddingSize': '99999-100000',
      'tlsSpoofMethod': 'nope',
      'tlsSpoofTtl': 999,
    });
    expect(bad.tlsFragmentSize, '10-100');
    expect(bad.tlsFragmentSleep, '50-200');
    expect(bad.tlsPaddingSize, '1200-1500');
    expect(bad.tlsSpoofMethod, 'wrong-sequence');
    expect(bad.tlsSpoofTtl, 8);
  });

  test('new protocol labels and transport labels are shown', () {
    expect(protocolLabel('dnstt'), 'DNSTT');
    expect(protocolLabel('masterdns'), 'MasterDNS');
    expect(protocolLabel('soar'), 'Soar');
    expect(protocolLabel('awg'), 'AmneziaWG');
    expect(protocolLabel('warp'), 'WARP');
    expect(protocolLabel('gooserelay'), 'GooseRelay');
    expect(protocolLabel('psiphon'), 'Psiphon');
    expect(transportLabel('xhttp'), 'XHTTP');
    expect(transportLabel('mkcp'), 'mKCP');
    expect(transportLabel('xdrive'), 'XDRIVE');
    final profile = VpnProfile(
      id: 'a2',
      name: 'Test',
      kind: ProfileKind.clipboard,
      active: true,
      rawContent: '',
      outbounds: [
        {
          'type': 'vless',
          'tag': 'xhttp',
          'transport': {'type': 'xhttp'},
        },
        {
          'type': 'vless',
          'tag': 'mkcp',
          'transport': {'type': 'mkcp'},
        },
        {
          'type': 'vless',
          'tag': 'xdrive',
          'transport': {'type': 'xdrive'},
        },
      ],
      endpoints: const [],
    );
    expect(profile.nodes.map((n) => n.protocol).toList(), [
      'VLESS · XHTTP',
      'VLESS · mKCP',
      'VLESS · XDRIVE',
    ]);
  });

  test(
    'DNS tunnel hidden helpers are excluded; the visible backend is labeled',
    () {
      final profile = VpnProfile(
        id: 'dns',
        name: 'DNS tunnels',
        kind: ProfileKind.clipboard,
        active: true,
        rawContent: '',
        outbounds: [
          {
            'type': 'dnstt',
            'tag': 'my-tunnel§hide§ § 0',
            'domain': 't.example.com',
          },
          {
            'type': 'socks',
            'tag': 'my-tunnel § 1',
            'detour': 'my-tunnel§hide§ § 0',
            'server': '127.0.0.1',
            'server_port': 1080,
          },
          {'type': 'masterdns', 'tag': 'md § 2', 'domains': 'v.example.com'},
        ],
        endpoints: const [],
      );
      final nodes = profile.nodes;
      expect(nodes, hasLength(2));
      expect(nodes[0].originalTag, 'my-tunnel § 1');
      expect(nodes[0].type, 'dnstt');
      expect(nodes[0].protocol, 'DNSTT');
      expect(nodes[1].type, 'masterdns');
      expect(nodes[1].protocol, 'MasterDNS');
      expect(isDnsTunnelType(nodes[0].type), isTrue);
      expect(isDnsTunnelType('vless'), isFalse);
      // Hidden helpers are still part of the config sent to the core.
      final config = buildMergedProfileConfig([profile]);
      expect(config, contains('§hide§'));
      expect(config, contains('"type":"dnstt"'));
      expect(config, contains('"detour":"pdns|my-tunnel§hide§ § 0"'));
    },
  );

  group('Windows logon auto-connect policy', () {
    VpnProfile profile({required bool withServers}) => VpnProfile(
      id: 'startup',
      name: 'Startup',
      kind: ProfileKind.clipboard,
      active: true,
      rawContent: '',
      outbounds: withServers
          ? [
              {'type': 'vless', 'tag': 'node'},
            ]
          : const [],
      endpoints: const [],
    );

    test(
      'connects on a logon launch when autostart is enabled and servers exist',
      () {
        expect(
          shouldAutoConnectAtWindowsStartup(
            launchedByAutostart: true,
            isWindows: true,
            autoStartEnabled: true,
            activeProfiles: [profile(withServers: true)],
          ),
          isTrue,
        );
      },
    );

    test('manual launch never auto-connects', () {
      expect(
        shouldAutoConnectAtWindowsStartup(
          launchedByAutostart: false,
          isWindows: true,
          autoStartEnabled: true,
          activeProfiles: [profile(withServers: true)],
        ),
        isFalse,
      );
    });

    test('disabled autostart or non-Windows launch stays idle', () {
      expect(
        shouldAutoConnectAtWindowsStartup(
          launchedByAutostart: true,
          isWindows: true,
          autoStartEnabled: false,
          activeProfiles: [profile(withServers: true)],
        ),
        isFalse,
      );
      expect(
        shouldAutoConnectAtWindowsStartup(
          launchedByAutostart: true,
          isWindows: false,
          autoStartEnabled: true,
          activeProfiles: [profile(withServers: true)],
        ),
        isFalse,
      );
    });

    test('a logon launch without usable servers stays idle', () {
      expect(
        shouldAutoConnectAtWindowsStartup(
          launchedByAutostart: true,
          isWindows: true,
          autoStartEnabled: true,
          activeProfiles: [profile(withServers: false)],
        ),
        isFalse,
      );
      expect(
        shouldAutoConnectAtWindowsStartup(
          launchedByAutostart: true,
          isWindows: true,
          autoStartEnabled: true,
          activeProfiles: const [],
        ),
        isFalse,
      );
    });
  });

  group('Auto-best picks the measured fastest node, not the first', () {
    CoreAutoGroup group() => CoreAutoGroup(
      tag: 'lowest',
      selectedTag: 'first',
      items: [
        CoreGroupItem(tag: 'first', urlTestDelay: 120),
        CoreGroupItem(tag: 'fast', urlTestDelay: 35),
        CoreGroupItem(tag: 'failed', urlTestDelay: 0),
        CoreGroupItem(tag: 'hidden-helper', urlTestDelay: 10),
        CoreGroupItem(tag: 'timed-out', urlTestDelay: 60000),
      ],
    );

    test('chooses the lowest positive delay among selectable nodes', () {
      final best = fastestAutoCandidate(
        group: group(),
        nodeTags: {'first', 'fast', 'failed', 'timed-out'},
      );
      expect(best?.tag, 'fast');
      expect(best?.delay, 35);
    });

    test('ignores failed, timed-out, hidden and missing nodes', () {
      final best = fastestAutoCandidate(
        group: group(),
        nodeTags: {'first', 'failed', 'timed-out'},
      );
      expect(best?.tag, 'first');
      expect(
        fastestAutoCandidate(
          group: CoreAutoGroup(
            tag: 'lowest',
            items: [
              CoreGroupItem(tag: 'failed', urlTestDelay: 0),
              CoreGroupItem(tag: 'timed-out', urlTestDelay: 60000),
            ],
          ),
          nodeTags: {'failed', 'timed-out'},
        ),
        isNull,
      );
      expect(fastestAutoCandidate(group: null, nodeTags: {'first'}), isNull);
    });

    test('current delay lookup treats failed nodes as unavailable', () {
      final g = group();
      expect(autoCandidateDelay(g, 'first'), 120);
      expect(autoCandidateDelay(g, 'failed'), isNull);
      expect(autoCandidateDelay(g, 'timed-out'), isNull);
      expect(autoCandidateDelay(g, 'missing'), isNull);
    });

    test(
      'initial choice is absolute, later switches use a small hysteresis',
      () {
        expect(
          shouldSwitchAutoBest(
            currentTag: null,
            currentDelay: null,
            bestTag: 'fast',
            bestDelay: 35,
          ),
          isTrue,
        );
        expect(
          shouldSwitchAutoBest(
            currentTag: 'fast',
            currentDelay: 35,
            bestTag: 'fast',
            bestDelay: 35,
          ),
          isFalse,
        );
        // A failed current node is replaced immediately.
        expect(
          shouldSwitchAutoBest(
            currentTag: 'first',
            currentDelay: null,
            bestTag: 'fast',
            bestDelay: 35,
          ),
          isTrue,
        );
        // Clearly faster: 40 ms beats 200 ms by more than 10%/10 ms.
        expect(
          shouldSwitchAutoBest(
            currentTag: 'first',
            currentDelay: 200,
            bestTag: 'fast',
            bestDelay: 40,
          ),
          isTrue,
        );
        // Jitter-sized difference: 92 ms vs 100 ms is not worth reconnecting.
        expect(
          shouldSwitchAutoBest(
            currentTag: 'first',
            currentDelay: 100,
            bestTag: 'fast',
            bestDelay: 92,
          ),
          isFalse,
        );
        expect(
          shouldSwitchAutoBest(
            currentTag: 'first',
            currentDelay: 100,
            bestTag: 'fast',
            bestDelay: 0,
          ),
          isFalse,
        );
      },
    );

    CoreAutoGroup qualityGroup() => CoreAutoGroup(
      tag: 'lowest',
      items: [
        CoreGroupItem(tag: 'low-ping', urlTestDelay: 20),
        CoreGroupItem(tag: 'fast-download', urlTestDelay: 90),
        CoreGroupItem(tag: 'udp-node', urlTestDelay: 25),
        CoreGroupItem(tag: 'failed', urlTestDelay: 0),
      ],
    );

    test('quality ranking prefers real download speed over low ping', () {
      final best = fastestAutoCandidate(
        group: qualityGroup(),
        nodeTags: {'low-ping', 'fast-download', 'udp-node', 'failed'},
        downloadSpeeds: {
          'low-ping': 50000,
          'fast-download': 2000000,
          'udp-node': 100000,
        },
        useQuality: true,
      );
      expect(best?.tag, 'fast-download');
      expect(best?.measuredSpeed, isTrue);
      expect(best?.speed, 2000000);
    });

    test('balanced quality score rejects a slightly faster node with twice the ping', () {
      final best = fastestAutoCandidate(
        group: CoreAutoGroup(
          tag: 'lowest',
          items: [
            CoreGroupItem(tag: 'mieru-like', urlTestDelay: 100),
            CoreGroupItem(tag: 'balanced', urlTestDelay: 50),
          ],
        ),
        nodeTags: {'mieru-like', 'balanced'},
        downloadSpeeds: {'mieru-like': 1100000, 'balanced': 1000000},
        useQuality: true,
      );
      expect(best?.tag, 'balanced');
      // Both speed and latency are normalized against the best candidate:
      // high-ping = (1.0 + 0.5) / 2 = 0.75; balanced = (0.909 + 1.0) / 2.
      expect(best?.score, closeTo(0.954545, 0.0001));
    });

    test('an unmeasured low-ping node is not excluded by a single measured Mieru-like node', () {
      final best = fastestAutoCandidate(
        group: CoreAutoGroup(
          tag: 'lowest',
          items: [
            CoreGroupItem(tag: 'mieru-like', urlTestDelay: 200),
            CoreGroupItem(tag: 'anytls-like', urlTestDelay: 100),
          ],
        ),
        nodeTags: {'mieru-like', 'anytls-like'},
        downloadSpeeds: {'mieru-like': 765000},
        useQuality: true,
      );
      // Mieru-like: (1.0 speed + 0.5 latency) / 2 = 0.75.
      // AnyTLS-like: (0.5 neutral prior + 1.0 latency) / 2 = 0.75; the lower
      // ping wins the tie instead of leaving the only measured node selected.
      expect(best?.tag, 'anytls-like');
      expect(best?.measuredSpeed, isFalse);
    });

    test('without speed data quality mode falls back to the lowest delay', () {
      final best = fastestAutoCandidate(
        group: qualityGroup(),
        nodeTags: {'low-ping', 'fast-download', 'udp-node'},
        useQuality: true,
      );
      expect(best?.tag, 'low-ping');
      expect(best?.measuredSpeed, isFalse);
    });

    test('mobile profile requires a measured speed for UDP-only nodes', () {
      final unverified = fastestAutoCandidate(
        group: CoreAutoGroup(
          tag: 'lowest',
          items: [
            CoreGroupItem(tag: 'udp-node', urlTestDelay: 15),
            CoreGroupItem(tag: 'tcp-node', urlTestDelay: 80),
          ],
        ),
        nodeTags: {'udp-node', 'tcp-node'},
        udpOnlyTags: {'udp-node'},
        mobileProfile: true,
      );
      expect(unverified?.tag, 'tcp-node');
      expect(
        autoCandidateForTag(
          group: CoreAutoGroup(
            tag: 'lowest',
            items: [CoreGroupItem(tag: 'udp-node', urlTestDelay: 15)],
          ),
          tag: 'udp-node',
          nodeTags: {'udp-node'},
          udpOnlyTags: {'udp-node'},
          mobileProfile: true,
        ),
        isNull,
      );
      final verified = fastestAutoCandidate(
        group: CoreAutoGroup(
          tag: 'lowest',
          items: [
            CoreGroupItem(tag: 'udp-node', urlTestDelay: 15),
            CoreGroupItem(tag: 'tcp-node', urlTestDelay: 80),
          ],
        ),
        nodeTags: {'udp-node', 'tcp-node'},
        downloadSpeeds: {'udp-node': 3000000},
        udpOnlyTags: {'udp-node'},
        mobileProfile: true,
        useQuality: true,
      );
      expect(verified?.tag, 'udp-node');
      expect(verified?.measuredSpeed, isTrue);
    });

    test(
      'quality switch uses a 15 percent margin and replaces failed nodes',
      () {
        AutoBestCandidate candidate(String tag, int delay, int speed) => (
          tag: tag,
          delay: delay,
          speed: speed,
          score: speed / 1200000,
          measuredSpeed: speed > 0,
        );
        final current = candidate('current', 50, 1000000);
        expect(
          shouldSwitchAutoCandidate(
            current: current,
            best: candidate('best', 50, 1100000),
            useQuality: true,
          ),
          isFalse,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: current,
            best: candidate('best', 50, 1200000),
            useQuality: true,
          ),
          isTrue,
        );
        // A subscription re-check may bypass the 15% margin, but never replaces
        // a node with itself or with a lower-scoring candidate.
        final slightlyBetter = (
          tag: 'best',
          delay: 50,
          speed: 1050000,
          score: 0.95,
          measuredSpeed: true,
        );
        final currentAtNinety = (
          tag: 'current',
          delay: 50,
          speed: 1000000,
          score: 0.90,
          measuredSpeed: true,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: currentAtNinety,
            best: slightlyBetter,
            useQuality: true,
            force: true,
          ),
          isTrue,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: slightlyBetter,
            best: slightlyBetter,
            useQuality: true,
            force: true,
          ),
          isFalse,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: candidate('current', 90, 0),
            best: candidate('best', 80, 0),
            useQuality: false,
            force: true,
          ),
          isTrue,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: candidate('current', 50, 0),
            best: candidate('best', 80, 100000),
            useQuality: true,
          ),
          isTrue,
        );
        expect(
          shouldSwitchAutoCandidate(
            current: null,
            best: candidate('best', 80, 100000),
            useQuality: true,
          ),
          isTrue,
        );
      },
    );
  });
}

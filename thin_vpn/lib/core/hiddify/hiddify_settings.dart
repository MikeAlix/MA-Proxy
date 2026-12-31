import 'dart:convert';
import 'dart:io';

import '../../hiddify/generated/v2/config/route_rule.pb.dart' as rr;
import '../../settings.dart';

const _ruRuleSetBase =
    'https://raw.githubusercontent.com/hiddify/hiddify-geo/rule-set/country';

const _lanCidrs = <String>[
  '10.0.0.0/8',
  '172.16.0.0/12',
  '192.168.0.0/16',
  '127.0.0.0/8',
  '169.254.0.0/16',
  '100.64.0.0/10',
  '::1/128',
  'fc00::/7',
  'fe80::/10',
];

const _ruDomainSuffixes = <String>[
  '.ru',
  '.рф',
  '.su',
  '.xn--p1ai',
];

/// URL-test cadence: 60 s on Android with the mobile profile enabled,
/// otherwise 300 s. Real-transfer SpeedTest probes are throttled separately.
int urlTestIntervalSeconds(AppSettings app, {required bool android}) =>
    android && app.mobileProfile ? 60 : 300;

/// Builds the JSON that Hiddify-core reads with ChangeHiddifySettings.
///
/// Hiddify-core fills everything omitted from its own defaults.  The values
/// here are the app's fixed policy: fastest working server, Russian sites
/// direct, the rest through the selected proxy, TUN, IPv4-only.
String buildHiddifySettingsJson(AppSettings app) {
  final android = Platform.isAndroid;
  // Windows per-app = Hiddify route rules matched against process paths/names.
  // Android per-app = the native VpnService allowlist (MaVpnService.openTun reads
  // the package names from AndroidBridge); the core config only picks the region
  // policy: ruDirect => built-in RU direct rules ('ru'), allProxy => 'other'.
  final perApp = android
      ? (app.perAppEnabled && app.perAppPackages.isNotEmpty)
      : app.hasPerAppSelection;
  final allProxy = app.allDomainsProxy;
  final settings = <String, dynamic>{
    // Windows per-app rules always carry their own RU/LAN rules, and "all domains
    // through proxy" must not get Hiddify's built-in RU-direct region rules.
    'region': (!android && perApp) || allProxy ? 'other' : 'ru',
    'default-proxy': 'lowest',
    'enable-full-config': false,
    'log-level': 'warn',
    'use-system-tls-engine': true,
    'certificate-store': 'chrome',
    'block-ads': false,
    'keep-top': 0,
    'resolve-destination': false,
    'block-quic': true,
    'bypass-lan': true,
    'ipv6-mode': 'ipv4_only',
    'remote-dns-address': app.remoteDnsAddress,
    'remote-dns-domain-strategy': '',
    'direct-dns-address': 'local',
    'direct-dns-domain-strategy': '',
    'independent-dns-cache': true,
    'enable-fake-dns': false,
    'connection-test-url': app.normalizedTestUrl,
    // Leave connection-test-urls unset: Hiddify-core then appends its own
    // fallbacks (Apple captive, Cloudflare, Google) after the selected URL.
    // A single ya.ru target could be blocked for a foreign exit and make a
    // healthy node look dead.
    'url-test-interval': urlTestIntervalSeconds(app, android: android),
    'enable-tun': true,
    'enable-tun-service': false,
    'set-system-proxy': false,
    'mixed-port': 12334,
    'enable-mixed-port': false,
    'tproxy-port': 12335,
    'redirect-port': 12336,
    'direct-port': 12337,
    'enable-tproxy-port': false,
    'enable-redirect-port': false,
    'enable-direct-port': false,
    'tun-implementation': 'sing15',
    'mtu': 9000,
    'strict-route': true,
    'auto-redirect': true,
    'kill-switch': false,
    'kill-switch-allow-lan': true,
    'kill-switch-firewall': true,
    'allow-connection-from-lan': false,
    'local-proxy-auth': false,
    'local-proxy-in-vpn': false,
    'enable-clash-api': false,
    'clash-api-port': 16756,
    'find-process': !android && perApp,
  };

  final tricks = <String, dynamic>{};
  if (app.tlsFragment) {
    tricks['enable-fragment'] = true;
    tricks['fragment-size'] = app.tlsFragmentSize;
    tricks['fragment-sleep'] = app.tlsFragmentSleep;
  }
  if (app.tlsFragment || app.tlsSpoofEnabled) {
    tricks['mixed-sni-case'] = app.tlsMixedSniCase;
  }
  if (app.tlsSpoofEnabled && app.tlsSpoofSni.trim().isNotEmpty) {
    tricks['spoof-sni'] = app.tlsSpoofSni.trim();
    tricks['spoof-method'] = app.tlsSpoofMethod;
    if (app.tlsSpoofMethod == 'fake-ttl') {
      tricks['spoof-ttl'] = app.tlsSpoofTtl;
    }
  }
  if (tricks.isNotEmpty) {
    settings['tls-tricks'] = tricks;
  }

  if (!android && perApp) {
    settings['route-rule'] = _buildPerAppRoutes(
      app.perAppPaths,
      ruDirect: !allProxy,
    );
  } else if (!allProxy) {
    settings['route-rule'] = _buildRussianRouteRules();
  }

  return jsonEncode(settings);
}

/// Per-app allowlist.  The rules keep the traffic of the chosen apps on the
/// selected proxy and everything else direct, while Russian domains and LAN
/// still go direct for everyone.  The two catch-all domain rules carry a
/// network condition on purpose: Hiddify-core adds a DNS rule only for
/// protocol-less rules, and without this every DNS query would be forced
/// direct through the catch-all.
Map<String, dynamic> _buildPerAppRoutes(
  List<String> paths, {
  required bool ruDirect,
}) {
  final processNames = paths
      .map((path) => path.replaceAll('\\', '/').split('/').last)
      .where((name) => name.isNotEmpty)
      .toSet()
      .toList();
  final rules = <rr.Rule>[];
  var order = 1;
  if (ruDirect) {
    rules.add(
      rr.Rule(
        listOrder: order++,
        enabled: true,
        name: 'ru-direct',
        outbound: rr.Outbound.direct,
        ruleSets: [
          '$_ruRuleSetBase/geosite-ru.srs',
          '$_ruRuleSetBase/geoip-ru.srs',
        ],
        domainSuffixes: _ruDomainSuffixes,
      ),
    );
  }
  rules.addAll([
    rr.Rule(
      listOrder: order++,
      enabled: true,
      name: 'lan-direct',
      outbound: rr.Outbound.direct,
      ipCidrs: _lanCidrs,
    ),
    rr.Rule(
      listOrder: order++,
      enabled: true,
      name: 'per-app-proxy',
      outbound: rr.Outbound.proxy,
      processPaths: paths,
      processNames: processNames,
    ),
    rr.Rule(
      listOrder: order++,
      enabled: true,
      name: 'other-tcp-direct',
      outbound: rr.Outbound.direct,
      network: rr.Network.tcp,
      domainRegexes: ['.*'],
    ),
    rr.Rule(
      listOrder: order++,
      enabled: true,
      name: 'other-udp-direct',
      outbound: rr.Outbound.direct,
      network: rr.Network.udp,
      domainRegexes: ['.*'],
    ),
    rr.Rule(
      listOrder: order++,
      enabled: true,
      name: 'other-ip-direct',
      outbound: rr.Outbound.direct,
      ipCidrs: ['0.0.0.0/0', '::/0'],
    ),
  ]);

  final json = rr.RouteRule(rules: rules).toProto3Json();
  return Map<String, dynamic>.from(json as Map);
}

/// Explicit RU direct rules for the normal (non-per-app) mode. Hiddify's
/// built-in region rule only adds `.ru`; add the Cyrillic and `.su` TLDs too
/// while keeping the same geo rule-sets and LAN bypass.
Map<String, dynamic> _buildRussianRouteRules() {
  final rules = <rr.Rule>[
    rr.Rule(
      listOrder: 1,
      enabled: true,
      name: 'ru-direct',
      outbound: rr.Outbound.direct,
      ruleSets: [
        '$_ruRuleSetBase/geosite-ru.srs',
        '$_ruRuleSetBase/geoip-ru.srs',
      ],
      domainSuffixes: _ruDomainSuffixes,
    ),
    rr.Rule(
      listOrder: 2,
      enabled: true,
      name: 'lan-direct',
      outbound: rr.Outbound.direct,
      ipCidrs: _lanCidrs,
    ),
  ];
  final json = rr.RouteRule(rules: rules).toProto3Json();
  return Map<String, dynamic>.from(json as Map);
}

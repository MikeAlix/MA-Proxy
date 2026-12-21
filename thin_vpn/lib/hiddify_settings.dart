import 'dart:convert';
import 'dart:io';

import 'hiddify/generated/v2/config/route_rule.pb.dart' as rr;

class DnsPreset {
  const DnsPreset(this.id, this.label, this.address);

  final String id;
  final String label;
  final String address;
}

const kDnsPresets = <DnsPreset>[
  DnsPreset('cloudflare', 'Cloudflare DoH', 'https://1.1.1.1/dns-query'),
  DnsPreset('google', 'Google DNS', 'tcp://8.8.8.8'),
  DnsPreset('quad9', 'Quad9', 'tcp://9.9.9.9'),
  DnsPreset('adguard', 'AdGuard DoH', 'https://dns.adguard-dns.com/dns-query'),
  DnsPreset('custom', 'Свой адрес', ''),
];

const _ruRuleSetBase =
    'https://raw.githubusercontent.com/hiddify/hiddify-geo/rule-set/country';
const kDefaultRussianTestUrl = 'https://ya.ru/robots.txt';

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

class AppSettings {
  AppSettings({
    this.dnsPreset = 'google',
    this.customDns = '',
    this.themeMode = 'system',
    this.autoStart = true,
    this.perAppEnabled = false,
    this.autoSelect = true,
    this.domainMode = 'ruDirect',
    this.language = 'ru',
    this.autoUpdateMinutes = 60,
    this.smartAutoSelect = true,
    this.mobileProfile = true,
    this.russianTestUrl = kDefaultRussianTestUrl,
    this.tlsFragment = false,
    List<String>? perAppPaths,
    List<String>? perAppPackages,
  })  : perAppPaths = perAppPaths ?? [],
        perAppPackages = perAppPackages ?? [];

  String dnsPreset;
  String customDns;
  String themeMode;
  bool autoStart;
  bool perAppEnabled;
  bool autoSelect;
  String domainMode;
  String language;
  /// How often URL subscriptions are refreshed in the background.
  /// 0 disables automatic checks.  Allowed: 0, 30, 60, 180, 360, 720, 1440.
  int autoUpdateMinutes;
  /// Rank auto-best candidates by real download speed as well as URL-test delay.
  bool smartAutoSelect;
  /// Android profile: 60 s URL tests, prefer TCP/TLS and trust UDP-only
  /// protocols only after a successful speed probe.
  bool mobileProfile;
  /// HTTPS endpoint used for URL/availability tests (Russian by default).
  String russianTestUrl;
  /// Experimental TLS fragmentation + mixed-case SNI for DPI-heavy networks.
  bool tlsFragment;
  /// Windows: executable paths of the apps whose traffic should go through the
  /// proxy (Hiddify `route-rule` process matching).
  List<String> perAppPaths;
  /// Android: package names of the apps allowed into the tunnel
  /// (`VpnService.Builder.addAllowedApplication`). Kept separate from the
  /// Windows paths so a settings file can move between platforms.
  List<String> perAppPackages;

  bool get hasPerAppSelection =>
      perAppEnabled && (perAppPaths.isNotEmpty || perAppPackages.isNotEmpty);
  bool get allDomainsProxy => domainMode == 'allProxy';
  String get normalizedTestUrl {
    final value = russianTestUrl.trim();
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return kDefaultRussianTestUrl;
    }
    return value;
  }
  static const autoUpdateChoices = <int>[0, 30, 60, 180, 360, 720, 1440];
  bool get autoUpdateEnabled => autoUpdateMinutes > 0;

  String get remoteDnsAddress {
    if (dnsPreset == 'custom') {
      final value = customDns.trim();
      return value.isEmpty ? 'https://1.1.1.1/dns-query' : value;
    }
    return kDnsPresets
        .firstWhere(
          (preset) => preset.id == dnsPreset,
          orElse: () => kDnsPresets[1],
        )
        .address;
  }

  Map<String, dynamic> toJson() => {
        'dnsPreset': dnsPreset,
        'customDns': customDns,
        'themeMode': themeMode,
        'autoStart': autoStart,
        'perAppEnabled': perAppEnabled,
        'autoSelect': autoSelect,
        'domainMode': domainMode,
        'language': language,
        'autoUpdateMinutes': autoUpdateMinutes,
        'smartAutoSelect': smartAutoSelect,
        'mobileProfile': mobileProfile,
        'russianTestUrl': normalizedTestUrl,
        'tlsFragment': tlsFragment,
        'perAppPaths': perAppPaths,
        'perAppPackages': perAppPackages,
      };

  static AppSettings fromJson(Map<String, dynamic> json) {
    final domainMode = json['domainMode']?.toString();
    final language = json['language']?.toString();
    final rawUpdate = json['autoUpdateMinutes'];
    final updateMinutes = rawUpdate is num
        ? rawUpdate.toInt()
        : int.tryParse(rawUpdate?.toString() ?? '') ?? 60;
    return AppSettings(
      dnsPreset: json['dnsPreset']?.toString() ?? 'google',
      customDns: json['customDns']?.toString() ?? '',
      themeMode: json['themeMode']?.toString() ?? 'system',
      autoStart: json['autoStart'] != false,
      perAppEnabled: json['perAppEnabled'] == true,
      autoSelect: json['autoSelect'] != false,
      domainMode: domainMode == 'allProxy' ? 'allProxy' : 'ruDirect',
      language: language == 'en' ? 'en' : 'ru',
      autoUpdateMinutes:
          AppSettings.autoUpdateChoices.contains(updateMinutes) ? updateMinutes : 60,
      smartAutoSelect: json['smartAutoSelect'] != false,
      mobileProfile: json['mobileProfile'] != false,
      russianTestUrl: json['russianTestUrl']?.toString() ?? kDefaultRussianTestUrl,
      tlsFragment: json['tlsFragment'] == true,
      perAppPaths: [
        for (final item in (json['perAppPaths'] as List? ?? const []))
          if (item.toString().trim().isNotEmpty) item.toString(),
      ],
      perAppPackages: [
        for (final item in (json['perAppPackages'] as List? ?? const []))
          if (item.toString().trim().isNotEmpty) item.toString().trim(),
      ],
    );
  }
}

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
    'use-xray-core-when-possible': false,
    'chain-status': 'off',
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
    'connection-test-urls': [app.normalizedTestUrl],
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

  if (app.tlsFragment) {
    settings['tls-tricks'] = {
      'enable-fragment': true,
      'fragment-size': '10-100',
      'fragment-sleep': '50-200',
      'mixed-sni-case': true,
    };
  }

  if (!android && perApp) {
    settings['route-rule'] = _buildPerAppRoutes(
      app.perAppPaths,
      ruDirect: !allProxy,
    );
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
        domainSuffixes: ['.ru'],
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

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

const kDefaultRussianTestUrl = 'https://ya.ru/robots.txt';

/// Normalizes a sing-box/Hiddify range such as `10-100` (or a single number).
String normalizeRange(String? value, String fallback, {required int max}) {
  final input = (value ?? '').trim();
  final match = RegExp(r'^(\d+)(?:-(\d+))?$').firstMatch(input);
  if (match == null) return fallback;
  final from = int.tryParse(match.group(1)!);
  final to = match.group(2) == null ? from : int.tryParse(match.group(2)!);
  if (from == null || to == null || from < 1 || to < from || to > max) {
    return fallback;
  }
  return from == to ? '$from' : '$from-$to';
}

class AppSettings {
  AppSettings({
    this.dnsPreset = 'google',
    this.customDns = '',
    this.themeMode = 'system',
    this.autoStart = true,
    this.perAppEnabled = false,
    this.autoSelect = true,
    this.selectedNodeTag,
    this.domainMode = 'ruDirect',
    this.language = 'ru',
    this.autoUpdateMinutes = 60,
    this.mobileProfile = true,
    this.russianTestUrl = kDefaultRussianTestUrl,
    this.tlsFragment = false,
    this.warpChainEnabled = false,
    this.warpChainRole = 'unblocker',
    this.warpMode = 'warp_auto',
    this.xrayCoreWhenPossible = false,
    this.tlsFragmentSize = '10-100',
    this.tlsFragmentSleep = '50-200',
    this.tlsMixedSniCase = true,
    this.tlsPadding = false,
    this.tlsPaddingSize = '1200-1500',
    this.tlsSpoofEnabled = false,
    this.tlsSpoofSni = 'www.google.com',
    this.tlsSpoofMethod = 'wrong-sequence',
    this.tlsSpoofTtl = 8,
    List<String>? perAppPaths,
    List<String>? perAppPackages,
  }) : perAppPaths = perAppPaths ?? [],
       perAppPackages = perAppPackages ?? [];

  String dnsPreset;
  String customDns;
  String themeMode;
  bool autoStart;
  bool perAppEnabled;
  bool autoSelect;

  /// Last manually chosen node (persisted together with autoSelect=false).
  String? selectedNodeTag;
  String domainMode;
  String language;

  /// How often URL subscriptions are refreshed in the background.
  /// 0 disables automatic checks.  Allowed: 0, 30, 60, 180, 360, 720, 1440.
  int autoUpdateMinutes;

  /// Android profile: 60 s URL tests, prefer TCP/TLS and trust UDP-only
  /// protocols only after a successful speed probe.
  bool mobileProfile;

  /// HTTPS endpoint used for URL/availability tests (Russian by default).
  String russianTestUrl;

  /// Experimental TLS fragmentation + mixed-case SNI for DPI-heavy networks.
  bool tlsFragment;

  // -------------------------------------------------------------------------
  // WARP chain (Hiddify-core `chain-status` + `extra-security`/`unblocker`).

  /// Enables a WARP hop around the main profile. No WARP account or server is
  /// required; the core registers a free account itself.
  bool warpChainEnabled;

  /// `unblocker` (WARP after the main profile, keeps route-01's RU split) or
  /// `extra_security` (WARP before the main profile, hides destinations).
  String warpChainRole;

  /// `warp_auto`, `warp` (WireGuard), `warp_awg` (AmneziaWG), `warp_masque`.
  String warpMode;

  // -------------------------------------------------------------------------
  // Hiddify-core parser compatibility.

  /// Hiddify setting `use-xray-core-when-possible`.
  bool xrayCoreWhenPossible;

  // -------------------------------------------------------------------------
  // Extended TLS tricks (`tls-tricks` in Hiddify settings).

  /// `fragment-size` for TLS fragmentation, e.g. `10-100`.
  String tlsFragmentSize;

  /// `fragment-sleep` for TLS fragmentation, e.g. `50-200`.
  String tlsFragmentSleep;

  /// Mixed-case SNI; applied whenever any TLS trick block is active.
  bool tlsMixedSniCase;

  /// TLS ClientHello padding extension (needs uTLS; core falls back to uTLS).
  bool tlsPadding;

  /// `padding-size`, e.g. `1200-1500` (1..16000).
  String tlsPaddingSize;

  /// Fake ClientHello before the real one (`spoof-sni`/`spoof-method`).
  bool tlsSpoofEnabled;

  /// Allowed fake SNI (must differ from the real server name).
  String tlsSpoofSni;

  /// `wrong-sequence`, `wrong-checksum`, `wrong-ack`, `wrong-md5`,
  /// `wrong-timestamp` or `fake-ttl`.
  String tlsSpoofMethod;

  /// TTL for the `fake-ttl` method (1..255; 0 = core default 8).
  int tlsSpoofTtl;

  static const warpRoles = <String>['unblocker', 'extra_security'];
  static const warpModes = <String>[
    'warp_auto',
    'warp',
    'warp_awg',
    'warp_masque',
  ];
  static const spoofMethods = <String>[
    'wrong-sequence',
    'wrong-checksum',
    'wrong-ack',
    'wrong-md5',
    'wrong-timestamp',
    'fake-ttl',
  ];

  /// Value sent as Hiddify `chain-status`.
  String get effectiveChainStatus {
    if (!warpChainEnabled) return 'off';
    return warpChainRole == 'extra_security' ? 'extra_security' : 'unblocker';
  }

  bool get hasTlsTricks => tlsFragment || tlsPadding || tlsSpoofEnabled;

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
    'selectedNodeTag': selectedNodeTag,
    'domainMode': domainMode,
    'language': language,
    'autoUpdateMinutes': autoUpdateMinutes,
    'mobileProfile': mobileProfile,
    'russianTestUrl': normalizedTestUrl,
    'tlsFragment': tlsFragment,
    'warpChainEnabled': warpChainEnabled,
    'warpChainRole': warpChainRole,
    'warpMode': warpMode,
    'xrayCoreWhenPossible': xrayCoreWhenPossible,
    'tlsFragmentSize': tlsFragmentSize,
    'tlsFragmentSleep': tlsFragmentSleep,
    'tlsMixedSniCase': tlsMixedSniCase,
    'tlsPadding': tlsPadding,
    'tlsPaddingSize': tlsPaddingSize,
    'tlsSpoofEnabled': tlsSpoofEnabled,
    'tlsSpoofSni': tlsSpoofSni,
    'tlsSpoofMethod': tlsSpoofMethod,
    'tlsSpoofTtl': tlsSpoofTtl,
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
    final fragment = json['tlsFragment'] == true;
    final role = json['warpChainRole']?.toString();
    final warpMode = json['warpMode']?.toString();
    final spoofMethod = json['tlsSpoofMethod']?.toString();
    final spoofTtlRaw = json['tlsSpoofTtl'];
    final spoofTtl = spoofTtlRaw is num
        ? spoofTtlRaw.toInt()
        : int.tryParse(spoofTtlRaw?.toString() ?? '') ?? 8;
    final spoofSni = json['tlsSpoofSni']?.toString().trim() ?? '';
    return AppSettings(
      dnsPreset: json['dnsPreset']?.toString() ?? 'google',
      customDns: json['customDns']?.toString() ?? '',
      themeMode: json['themeMode']?.toString() ?? 'system',
      autoStart: json['autoStart'] != false,
      perAppEnabled: json['perAppEnabled'] == true,
      autoSelect: json['autoSelect'] != false,
      selectedNodeTag: json['selectedNodeTag']?.toString(),
      domainMode: domainMode == 'allProxy' ? 'allProxy' : 'ruDirect',
      language: language == 'en' ? 'en' : 'ru',
      autoUpdateMinutes: AppSettings.autoUpdateChoices.contains(updateMinutes)
          ? updateMinutes
          : 60,
      mobileProfile: json['mobileProfile'] != false,
      russianTestUrl:
          json['russianTestUrl']?.toString() ?? kDefaultRussianTestUrl,
      tlsFragment: fragment,
      warpChainEnabled: json['warpChainEnabled'] == true,
      warpChainRole: warpRoles.contains(role) ? role! : 'unblocker',
      warpMode: warpModes.contains(warpMode) ? warpMode! : 'warp_auto',
      xrayCoreWhenPossible: json['xrayCoreWhenPossible'] == true,
      tlsFragmentSize: normalizeRange(
        json['tlsFragmentSize']?.toString(),
        '10-100',
        max: 60000,
      ),
      tlsFragmentSleep: normalizeRange(
        json['tlsFragmentSleep']?.toString(),
        '50-200',
        max: 60000,
      ),
      // Older settings enabled mixed-case SNI together with fragmentation.
      tlsMixedSniCase: json.containsKey('tlsMixedSniCase')
          ? json['tlsMixedSniCase'] == true
          : fragment,
      tlsPadding: json['tlsPadding'] == true,
      tlsPaddingSize: normalizeRange(
        json['tlsPaddingSize']?.toString(),
        '1200-1500',
        max: 16000,
      ),
      tlsSpoofEnabled: json['tlsSpoofEnabled'] == true,
      tlsSpoofSni: spoofSni.isEmpty ? 'www.google.com' : spoofSni,
      tlsSpoofMethod: spoofMethods.contains(spoofMethod)
          ? spoofMethod!
          : 'wrong-sequence',
      tlsSpoofTtl: spoofTtl >= 1 && spoofTtl <= 255 ? spoofTtl : 8,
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

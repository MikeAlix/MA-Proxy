/// Where a subscription came from.  Kept only for display and refresh logic.
enum ProfileKind { url, file, clipboard }

/// Remove Hiddify's internal disambiguation markers from a node tag for the UI.
String cleanDisplayTag(String tag) {
  final withoutNumber = tag.replaceFirst(RegExp(r'\s*§\s*\d+\s*$'), '');
  return withoutNumber.replaceAll('§hide§', '').trim();
}

String protocolLabel(String type) {
  switch (type) {
    case 'vless':
      return 'VLESS';
    case 'vmess':
      return 'VMess';
    case 'trojan':
      return 'Trojan';
    case 'shadowsocks':
      return 'Shadowsocks';
    case 'shadowsocksr':
      return 'ShadowsocksR';
    case 'hysteria':
      return 'Hysteria';
    case 'hysteria2':
      return 'Hysteria2';
    case 'tuic':
      return 'TUIC';
    case 'wireguard':
      return 'WireGuard';
    case 'anytls':
      return 'AnyTLS';
    case 'ssh':
      return 'SSH';
    case 'naive':
      return 'Naive';
    case 'mieru':
      return 'Mieru';
    case 'shadowtls':
      return 'ShadowTLS';
    case 'snell':
      return 'Snell';
    case 'socks':
      return 'SOCKS';
    case 'http':
      return 'HTTP';
    case 'juicity':
      return 'Juicity';
    case 'trusttunnel':
      return 'TrustTunnel';
    case 'tor':
      return 'Tor';
    case 'shadowquic':
      return 'ShadowQUIC';
    case 'dnstt':
      return 'DNSTT';
    case 'masterdns':
      return 'MasterDNS';
    case 'soar':
      return 'Soar';
    case 'awg':
      return 'AmneziaWG';
    case 'warp':
      return 'WARP';
    case 'masque':
      return 'MASQUE';
    case 'gooserelay':
      return 'GooseRelay';
    case 'psiphon':
      return 'Psiphon';
    case 'sudoku':
      return 'Sudoku';
    default:
      return type.isEmpty ? 'PROXY' : type.toUpperCase();
  }
}

/// Display name for a transport inside VLESS/VMess/Trojan.
String transportLabel(String type) {
  switch (type.toLowerCase()) {
    case 'xhttp':
      return 'XHTTP';
    case 'mkcp':
    case 'kcp':
      return 'mKCP';
    case 'xdrive':
      return 'XDRIVE';
    case 'ws':
    case 'websocket':
      return 'WebSocket';
    case 'grpc':
      return 'gRPC';
    case 'quic':
      return 'QUIC';
    case 'http':
      return 'HTTP';
    case 'httpupgrade':
      return 'HTTPUpgrade';
    case 'splithttp':
      return 'SplitHTTP';
    default:
      return '';
  }
}

/// Outbound/endpoint types of DNS tunnels.  They are valid proxies but are
/// very slow and only carry TCP; MA Proxy keeps them for manual/emergency use.
const dnsTunnelTypes = <String>{'dnstt', 'masterdns', 'soar'};

bool isDnsTunnelType(String type) =>
    dnsTunnelTypes.contains(type.toLowerCase());

List<Map<String, dynamic>> _maps(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

class VpnNode {
  VpnNode({
    required this.profileId,
    required this.originalTag,
    required this.type,
    required this.name,
    required this.sourceName,
    this.transport = '',
  });

  final String profileId;
  final String originalTag;
  final String type;
  final String name;
  final String sourceName;
  final String transport;

  String get internalTag => internalTagFor(profileId, originalTag);
  String get protocol {
    final base = protocolLabel(type);
    final extra = transportLabel(transport);
    if (extra.isEmpty || base.toUpperCase().contains(extra.toUpperCase())) {
      return base;
    }
    return '$base · $extra';
  }
}

String internalTagFor(String profileId, String originalTag) =>
    'p$profileId|$originalTag';

class VpnProfile {
  VpnProfile({
    required this.id,
    required this.name,
    required this.kind,
    this.url,
    required this.active,
    required this.rawContent,
    required this.outbounds,
    required this.endpoints,
    this.updatedAt,
    this.lastError,
  });

  final String id;
  String name;
  ProfileKind kind;
  String? url;
  bool active;
  String rawContent;
  List<Map<String, dynamic>> outbounds;
  List<Map<String, dynamic>> endpoints;
  DateTime? updatedAt;
  String? lastError;

  List<VpnNode> get nodes {
    final result = <VpnNode>[];
    final byTag = <String, Map<String, dynamic>>{};
    for (final item in [...outbounds, ...endpoints]) {
      final tag = item['tag'];
      if (tag is String) byTag[tag] = item;
    }

    String transportOf(Map<String, dynamic> item) {
      final transport = item['transport'];
      if (transport is Map) return transport['type']?.toString() ?? '';
      return '';
    }

    String effectiveType(Map<String, dynamic> item) {
      final own = item['type']?.toString() ?? 'proxy';
      final detour = item['detour'];
      if (detour is String) {
        final targetType = byTag[detour]?['type']?.toString() ?? '';
        if (dnsTunnelTypes.contains(targetType.toLowerCase()))
          return targetType;
      }
      return own;
    }

    for (final outbound in outbounds) {
      final tag = outbound['tag'];
      if (tag is! String) continue;
      // Hiddify marks helper outbounds (for example the DNSTT tunnel behind a
      // visible SOCKS backend) with §hide§.  They are not selectable nodes.
      if (tag.contains('§hide§')) continue;
      result.add(
        VpnNode(
          profileId: id,
          originalTag: tag,
          type: effectiveType(outbound),
          name: cleanDisplayTag(tag),
          sourceName: name,
          transport: transportOf(outbound),
        ),
      );
    }
    for (final endpoint in endpoints) {
      final tag = endpoint['tag'];
      if (tag is! String) continue;
      if (tag.contains('§hide§')) continue;
      result.add(
        VpnNode(
          profileId: id,
          originalTag: tag,
          type: effectiveType(endpoint),
          name: cleanDisplayTag(tag),
          sourceName: name,
          transport: transportOf(endpoint),
        ),
      );
    }
    return result;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    if (url != null) 'url': url,
    'active': active,
    'rawContent': rawContent,
    'outbounds': outbounds,
    'endpoints': endpoints,
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
    if (lastError != null) 'lastError': lastError,
  };

  static VpnProfile fromJson(Map<String, dynamic> json) {
    final kindName = json['kind']?.toString() ?? 'clipboard';
    final kind = ProfileKind.values.firstWhere(
      (value) => value.name == kindName,
      orElse: () => ProfileKind.clipboard,
    );
    return VpnProfile(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Подписка',
      kind: kind,
      url: json['url']?.toString(),
      active: json['active'] == true,
      rawContent: json['rawContent']?.toString() ?? '',
      outbounds: _maps(json['outbounds']),
      endpoints: _maps(json['endpoints']),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
      lastError: json['lastError']?.toString(),
    );
  }
}

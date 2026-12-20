import 'dart:convert';

/// Where a subscription came from.  Kept only for display and refresh logic.
enum ProfileKind { url, file, clipboard }

const _nonProxyTypes = <String>{
  'selector',
  'urltest',
  'direct',
  'block',
  'dns',
  'custom',
  'load-balancer',
};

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
    default:
      return type.isEmpty ? 'PROXY' : type.toUpperCase();
  }
}

List<Map<String, dynamic>> _maps(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

/// The proxy outbounds of a parsed sing-box config.  Provider selector and
/// urltest groups are dropped: Hiddify-core builds its own automatic groups.
List<Map<String, dynamic>> leafOutboundsFromConfig(Map<String, dynamic> config) {
  return [
    for (final outbound in _maps(config['outbounds']))
      if (!_nonProxyTypes.contains(outbound['type'])) outbound,
  ];
}

List<Map<String, dynamic>> endpointsFromConfig(Map<String, dynamic> config) {
  return _maps(config['endpoints']);
}

class VpnNode {
  VpnNode({
    required this.profileId,
    required this.originalTag,
    required this.type,
    required this.name,
    required this.sourceName,
  });

  final String profileId;
  final String originalTag;
  final String type;
  final String name;
  final String sourceName;

  String get internalTag => internalTagFor(profileId, originalTag);
  String get protocol => protocolLabel(type);
}

String internalTagFor(String profileId, String originalTag) => 'p$profileId|$originalTag';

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
    for (final outbound in outbounds) {
      final tag = outbound['tag'];
      if (tag is! String) continue;
      result.add(
        VpnNode(
          profileId: id,
          originalTag: tag,
          type: outbound['type']?.toString() ?? 'proxy',
          name: cleanDisplayTag(tag),
          sourceName: name,
        ),
      );
    }
    for (final endpoint in endpoints) {
      final tag = endpoint['tag'];
      if (tag is! String) continue;
      result.add(
        VpnNode(
          profileId: id,
          originalTag: tag,
          type: endpoint['type']?.toString() ?? 'endpoint',
          name: cleanDisplayTag(tag),
          sourceName: name,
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

/// The merged profile Hiddify-core is asked to run.  It contains only
/// outbounds and endpoints; Hiddify-core adds DNS, routes, TUN and the auto
/// selection groups from its own options.
String buildMergedProfileConfig(Iterable<VpnProfile> activeProfiles) {
  final outbounds = <Map<String, dynamic>>[];
  final endpoints = <Map<String, dynamic>>[];
  for (final profile in activeProfiles) {
    final localTags = <String, String>{};
    for (final outbound in [...profile.outbounds, ...profile.endpoints]) {
      final tag = outbound['tag'];
      if (tag is String) localTags[tag] = internalTagFor(profile.id, tag);
    }
    for (final source in [profile.outbounds, profile.endpoints]) {
      for (final item in source) {
        final tag = item['tag'];
        if (tag is! String) continue;
        final copy = Map<String, dynamic>.from(item);
        copy['tag'] = localTags[tag]!;
        final detour = copy['detour'];
        if (detour is String) copy['detour'] = localTags[detour] ?? detour;
        (source == profile.outbounds ? outbounds : endpoints).add(copy);
      }
    }
  }
  return jsonEncode({
    'outbounds': outbounds,
    'endpoints': endpoints,
  });
}

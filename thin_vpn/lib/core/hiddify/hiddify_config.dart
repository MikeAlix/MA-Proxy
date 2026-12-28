import 'dart:convert';

import '../../models.dart';

const _nonProxyTypes = <String>{
  'selector',
  'urltest',
  'direct',
  'block',
  'dns',
  'custom',
  'load-balancer',
};

List<Map<String, dynamic>> _maps(dynamic value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}

/// The proxy outbounds of a parsed sing-box config.  Provider selector and
/// urltest groups are dropped: the Hiddify core builds its own automatic groups.
List<Map<String, dynamic>> leafOutboundsFromConfig(
  Map<String, dynamic> config,
) {
  return [
    for (final outbound in _maps(config['outbounds']))
      if (!_nonProxyTypes.contains(outbound['type'])) outbound,
  ];
}

List<Map<String, dynamic>> endpointsFromConfig(Map<String, dynamic> config) {
  return _maps(config['endpoints']);
}

/// The merged profile config sent to Hiddify-core.
///
/// This belongs to the Hiddify adapter, not to the application model: a
/// different core may generate a completely different configuration format
/// from the same [VpnProfile] list.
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
  return jsonEncode({'outbounds': outbounds, 'endpoints': endpoints});
}

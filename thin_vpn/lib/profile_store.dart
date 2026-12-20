import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'models.dart';

class ProfileStore {
  ProfileStore(this.file);

  final File file;
  final List<VpnProfile> profiles = [];

  Future<void> load() async {
    profiles.clear();
    if (!await file.exists()) return;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map) return;
      final list = decoded['profiles'];
      if (list is! List) return;
      for (final item in list) {
        if (item is Map) {
          final profile = VpnProfile.fromJson(Map<String, dynamic>.from(item));
          if (profile.id.isNotEmpty) profiles.add(profile);
        }
      }
    } catch (_) {
      // A broken profile file must not prevent the app from starting.  The
      // user can import the subscriptions again; the old file is kept.
    }
  }

  Future<void> save() async {
    await file.parent.create(recursive: true);
    final payload = jsonEncode({
      'version': 1,
      'profiles': [for (final profile in profiles) profile.toJson()],
    });
    await file.writeAsString(payload, flush: true);
  }

  VpnProfile create({
    required ProfileKind kind,
    required String name,
    required String rawContent,
    required List<Map<String, dynamic>> outbounds,
    required List<Map<String, dynamic>> endpoints,
    String? url,
    bool active = true,
  }) {
    final now = DateTime.now();
    final profile = VpnProfile(
      id: newProfileId(),
      name: name,
      kind: kind,
      url: url,
      active: active,
      rawContent: rawContent,
      outbounds: outbounds,
      endpoints: endpoints,
      updatedAt: now,
    );
    profiles.add(profile);
    return profile;
  }

  VpnProfile? byId(String id) {
    for (final profile in profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  Future<void> remove(VpnProfile profile) async {
    profiles.remove(profile);
    await save();
  }

  VpnProfile? findByUrl(String url) {
    for (final profile in profiles) {
      if (profile.url == url) return profile;
    }
    return null;
  }

  static String newProfileId() {
    final random = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < 8; i++) {
      buffer.write(random.nextInt(16).toRadixString(16));
    }
    return '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${buffer.toString()}';
  }
}

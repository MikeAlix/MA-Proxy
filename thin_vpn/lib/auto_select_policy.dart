import 'dart:math' as math;

import 'hiddify/generated/v2/hcore/hcore.pb.dart';

/// Delays at or above this value are Hiddify's failed/timed-out results.
const int autoBestMaxDelayMs = 60000;

/// Protocols whose transport is UDP-only (QUIC or WireGuard). On cellular a
/// node of these protocols is trusted only after its real download speed was
/// measured in this session.
const Set<String> udpOnlyProtocols = {
  'hysteria',
  'hysteria2',
  'tuic',
  'wireguard',
  'juicity',
  'shadowquic',
};

/// Speed-based candidates must beat the current node by this factor.
const double autoBestSpeedImprovement = 1.15;

typedef AutoBestCandidate = ({
  String tag,
  int delay,
  int speed,
  double score,
  bool measuredSpeed,
});

List<AutoBestCandidate> _candidates({
  required OutboundGroup? group,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  bool mobileProfile = false,
  bool useQuality = false,
}) {
  if (group == null) return const [];
  final result = <AutoBestCandidate>[];
  for (final item in group.items) {
    final tag = item.tag;
    final delay = item.urlTestDelay;
    if (!nodeTags.contains(tag)) continue;
    if (delay <= 0 || delay >= autoBestMaxDelayMs) continue;
    final rawSpeed = downloadSpeeds[tag] ?? 0;
    final measuredSpeed = useQuality && rawSpeed > 0;
    // A UDP-only node without a fresh speed result is not allowed to win on
    // cellular: its URL-test ping can look good while the operator throttles
    // or drops the actual QUIC/UDP payload.
    if (mobileProfile && udpOnlyTags.contains(tag) && !measuredSpeed) {
      continue;
    }
    final speed = measuredSpeed ? rawSpeed : 0;
    // Prefer throughput, with a small latency penalty so a very slow RTT still
    // matters when two nodes have similar transfer rates.
    final score = measuredSpeed
        ? speed / (1 + delay / 1000)
        : 1000000000 / (1 + delay);
    result.add((
      tag: tag,
      delay: delay,
      speed: speed,
      score: score,
      measuredSpeed: measuredSpeed,
    ));
  }
  return result;
}

/// Picks the best measured, selectable auto-best node.
///
/// With [useQuality] and at least one fresh download speed result, only nodes
/// with a real speed measurement compete, ranked by `speed / (1 + delay/1s)`.
/// Until speed results exist (or when quality ranking is off) this falls back
/// to the lowest URL-test delay.
///
/// The `lowest` group is the source of truth for both membership and delay:
/// hidden helper outbounds and groups are not selectable from the `select`
/// selector, so only its items whose tags are real [nodeTags] are considered.
AutoBestCandidate? fastestAutoCandidate({
  required OutboundGroup? group,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  bool mobileProfile = false,
  bool useQuality = false,
}) {
  final candidates = _candidates(
    group: group,
    nodeTags: nodeTags,
    downloadSpeeds: downloadSpeeds,
    udpOnlyTags: udpOnlyTags,
    mobileProfile: mobileProfile,
    useQuality: useQuality,
  );
  if (candidates.isEmpty) return null;

  if (useQuality) {
    final measured = candidates.where((c) => c.measuredSpeed).toList();
    if (measured.isNotEmpty) {
      measured.sort((a, b) {
        final byScore = b.score.compareTo(a.score);
        if (byScore != 0) return byScore;
        final byDelay = a.delay.compareTo(b.delay);
        if (byDelay != 0) return byDelay;
        return a.tag.compareTo(b.tag);
      });
      return measured.first;
    }
  }

  candidates.sort((a, b) {
    final byDelay = a.delay.compareTo(b.delay);
    if (byDelay != 0) return byDelay;
    final bySpeed = b.speed.compareTo(a.speed);
    if (bySpeed != 0) return bySpeed;
    return a.tag.compareTo(b.tag);
  });
  return candidates.first;
}

/// Returns the current candidate record for [tag], or null when it is no
/// longer measured/allowed (for example a failed node or an unverified UDP
/// protocol on cellular).
AutoBestCandidate? autoCandidateForTag({
  required OutboundGroup? group,
  required String? tag,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  bool mobileProfile = false,
  bool useQuality = false,
}) {
  if (tag == null || tag.isEmpty) return null;
  for (final candidate in _candidates(
    group: group,
    nodeTags: nodeTags,
    downloadSpeeds: downloadSpeeds,
    udpOnlyTags: udpOnlyTags,
    mobileProfile: mobileProfile,
    useQuality: useQuality,
  )) {
    if (candidate.tag == tag) return candidate;
  }
  return null;
}

/// The current delay of [tag] in the latest `lowest` group, or null when the
/// node has no working measured result.
int? autoCandidateDelay(OutboundGroup? group, String? tag) {
  if (group == null || tag == null || tag.isEmpty) return null;
  for (final item in group.items) {
    if (item.tag != tag) continue;
    final delay = item.urlTestDelay;
    if (delay <= 0 || delay >= autoBestMaxDelayMs) return null;
    return delay;
  }
  return null;
}

/// Whether the app should replace the current auto-selected node by [bestTag].
///
/// The first choice is always the absolute fastest measured node. Later
/// changes use a small hysteresis (10 ms or 10% of the current delay) so ping
/// jitter does not repeatedly interrupt connections. A node that failed its
/// test is replaced immediately.
bool shouldSwitchAutoBest({
  required String? currentTag,
  required int? currentDelay,
  required String bestTag,
  required int bestDelay,
}) {
  if (bestDelay <= 0 || bestDelay >= autoBestMaxDelayMs) return false;
  if (currentTag == null || currentTag.isEmpty) return true;
  if (currentTag == bestTag) return false;
  if (currentDelay == null ||
      currentDelay <= 0 ||
      currentDelay >= autoBestMaxDelayMs) {
    return true;
  }
  final margin = math.max(10, (currentDelay * 0.10).round());
  return bestDelay + margin < currentDelay;
}

/// Compares the current and best candidates, using speed with a 15% margin
/// when real speed results exist, otherwise falling back to the latency rule.
bool shouldSwitchAutoCandidate({
  required AutoBestCandidate? current,
  required AutoBestCandidate best,
  required bool useQuality,
}) {
  if (current == null) return true;
  if (current.tag == best.tag) return false;
  if (useQuality && best.measuredSpeed) {
    if (!current.measuredSpeed) return true;
    return best.score > current.score * autoBestSpeedImprovement;
  }
  return shouldSwitchAutoBest(
    currentTag: current.tag,
    currentDelay: current.delay,
    bestTag: best.tag,
    bestDelay: best.delay,
  );
}

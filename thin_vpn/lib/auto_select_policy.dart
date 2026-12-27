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

/// A later quality-score change must beat the current node by this factor.
const double autoBestSpeedImprovement = 1.15;

/// Neutral speed assumption for a reachable node that has not produced a
/// speed result yet (half of the best measured speed). This keeps an
/// unmeasured low-ping node from being silently excluded just because the
/// first/only speed test that finished belongs to Mieru or another node.
const double autoBestUnmeasuredSpeedPrior = 0.5;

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
  final raw = <({String tag, int delay, int speed, bool measuredSpeed})>[];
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
    raw.add((
      tag: tag,
      delay: delay,
      speed: measuredSpeed ? rawSpeed : 0,
      measuredSpeed: measuredSpeed,
    ));
  }
  if (raw.isEmpty) return const [];

  // The quality score is the equal-weight average of two normalized values:
  //   speed  = speed / best measured speed      (1 for the fastest node)
  //   latency = best measured RTT / node RTT    (1 for the lowest-ping node)
  // A node that is only slightly faster but has a 2× higher ping therefore
  // loses to the balanced node. The old speed/(1+delay) formula was dominated
  // by throughput for typical sub-200 ms pings.
  final measured = raw.where((c) => c.measuredSpeed).toList();
  final maxSpeed = measured.isEmpty
      ? 1
      : measured.map((c) => c.speed).reduce(math.max);
  // Normalize latency against every reachable candidate, including a node
  // whose speed test is still queued; otherwise its 2× lower ping could be
  // lost when the only measured node has a higher delay.
  final minDelay = raw.map((c) => c.delay).reduce(math.min);

  return raw.map((c) {
    final speedNorm = c.measuredSpeed
        ? c.speed / maxSpeed
        : (measured.isEmpty ? 0.0 : autoBestUnmeasuredSpeedPrior);
    final latencyNorm = minDelay / c.delay;
    final score = (speedNorm + latencyNorm) / 2;
    return (
      tag: c.tag,
      delay: c.delay,
      speed: c.speed,
      score: score,
      measuredSpeed: c.measuredSpeed,
    );
  }).toList();
}

/// Picks the best measured, selectable auto-best node.
///
/// With [useQuality] and at least one fresh download speed result, all
/// reachable nodes compete, ranked by the balanced normalized average of
/// download speed and RTT (equal weights). A node without a speed result uses
/// a neutral 0.5 speed prior until its own measurement arrives.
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

  if (useQuality && candidates.any((c) => c.measuredSpeed)) {
    candidates.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byDelay = a.delay.compareTo(b.delay);
      if (byDelay != 0) return byDelay;
      return a.tag.compareTo(b.tag);
    });
    return candidates.first;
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
  bool force = false,
}) {
  if (current == null) return true;
  if (current.tag == best.tag) return false;
  if (useQuality && (best.measuredSpeed || current.measuredSpeed)) {
    if (force) return best.score > current.score;
    return best.score > current.score * autoBestSpeedImprovement;
  }
  // A post-subscription re-check uses the absolute best of the current
  // candidates; normal periodic checks keep the latency hysteresis.
  if (force) return true;
  return shouldSwitchAutoBest(
    currentTag: current.tag,
    currentDelay: current.delay,
    bestTag: best.tag,
    bestDelay: best.delay,
  );
}

import 'dart:math' as math;

import 'core/core_contract.dart';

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
  'awg',
};

/// True for protocols/links whose actual transport is UDP. Mieru supports both
/// TCP and UDP, so its variant is distinguished by the transport/name suffix.
bool isUdpOnlyNode({
  required String type,
  required String name,
  String transport = '',
}) {
  final protocol = type.toLowerCase();
  if (udpOnlyProtocols.contains(protocol)) return true;
  if (protocol == 'mieru') {
    if (transport.toLowerCase() == 'udp') return true;
    final tag = name.toLowerCase();
    if (RegExp(r'(^|[-_ ])udp($|[-_ ])').hasMatch(tag)) return true;
  }
  return false;
}

/// A later quality-score change must beat the current node by this factor.
const double autoBestSpeedImprovement = 1.15;

/// SSH is a reserve protocol: it is only considered in auto mode when no
/// ordinary node works, or when every working ordinary node is measurably
/// slow. 512 KiB/s is roughly 4 Mbit/s.
const int autoBestSshSlowSpeedBytesPerSec = 512 * 1024;

/// A slow ordinary pool is only abandoned for SSH when SSH is at least this
/// much faster (measured, not by ping).
const double autoBestSshTakeoverFactor = 1.5;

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
  required CoreAutoGroup? group,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  bool mobileProfile = false,
  bool useQuality = false,
}) {
  if (group == null) return const [];
  var raw = <({String tag, int delay, int speed, bool measuredSpeed})>[];
  for (final item in group.items) {
    final tag = item.tag;
    final delay = item.urlTestDelay;
    if (!nodeTags.contains(tag)) continue;
    if (delay <= 0 || delay >= autoBestMaxDelayMs) continue;
    final rawSpeed = downloadSpeeds[tag] ?? 0;
    final measuredSpeed = useQuality && rawSpeed > 0;
    raw.add((
      tag: tag,
      delay: delay,
      speed: measuredSpeed ? rawSpeed : 0,
      measuredSpeed: measuredSpeed,
    ));
  }
  if (raw.isEmpty) return const [];

  // On cellular, UDP is commonly throttled or dropped while TCP still works.
  // Prefer any working TCP node; only fall back to UDP when no TCP node has a
  // successful URL test. Unmeasured UDP is allowed in that fallback case too,
  // because otherwise a UDP-only subscription could never connect.
  if (mobileProfile) {
    final tcp = raw.where((c) => !udpOnlyTags.contains(c.tag)).toList();
    if (tcp.isNotEmpty) raw = tcp;
  }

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
  required CoreAutoGroup? group,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  Set<String> sshTags = const {},
  Set<String> preferredTags = const {},
  String? currentTag,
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

  // SSH does not compete with working ordinary protocols. Keep SSH out of
  // the pool while any ordinary node works, unless every working ordinary
  // node has a measured slow speed and SSH is clearly faster. If SSH is
  // already selected, keep it while ordinary nodes stay unmeasured/slow so a
  // temporary speed fluctuation does not bounce the connection back and forth.
  final ssh = candidates.where((c) => sshTags.contains(c.tag)).toList();
  final ordinary = candidates.where((c) => !sshTags.contains(c.tag)).toList();
  final currentIsSsh = currentTag != null && sshTags.contains(currentTag);
  final currentHealthySsh =
      currentIsSsh && ssh.any((c) => c.tag == currentTag);
  var pool = candidates;
  var preferFastestMeasuredSsh = false;
  if (ssh.isNotEmpty && ordinary.isNotEmpty) {
    final measuredOrdinary =
        ordinary.where((c) => c.measuredSpeed).toList();
    final measuredSsh = ssh.where((c) => c.measuredSpeed).toList();
    if (measuredOrdinary.isEmpty) {
      // The ordinary node works (URL test passed) but its speed is not known
      // yet. Do not keep SSH on missing data: a healthy ping is enough to
      // return to the ordinary pool. SSH may come back only after the ordinary
      // pool is measured slow (or when it has no working node at all).
      pool = ordinary;
    } else {
      final bestOrdinarySpeed = measuredOrdinary
          .map((c) => c.speed)
          .reduce(math.max);
      if (bestOrdinarySpeed >= autoBestSshSlowSpeedBytesPerSec) {
        // Ordinary protocols are healthy enough: SSH is excluded entirely.
        pool = ordinary;
      } else if (currentHealthySsh) {
        // Stay on SSH while ordinary nodes remain slow; return to ordinary
        // only once their measured speed recovers above the threshold.
        pool = ssh;
      } else {
        final fastestSshSpeed = measuredSsh.isEmpty
            ? 0
            : measuredSsh.map((c) => c.speed).reduce(math.max);
        if (measuredSsh.isNotEmpty &&
            fastestSshSpeed >=
                bestOrdinarySpeed * autoBestSshTakeoverFactor) {
          pool = measuredSsh;
          preferFastestMeasuredSsh = true;
        } else {
          pool = ordinary;
        }
      }
    }
  }
  if (pool.isEmpty) pool = candidates;
  // Protocol rotation narrows the ordinary pool to the protocol selected for
  // this rotation window. If that protocol has no healthy node, fall back to
  // the normal pool so a dead protocol never blocks the connection.
  if (preferredTags.isNotEmpty) {
    final preferred = pool.where((c) => preferredTags.contains(c.tag)).toList();
    if (preferred.isNotEmpty) pool = preferred;
  }

  if (preferFastestMeasuredSsh) {
    // SSH ping is a poor quality signal; pick the fastest measured SSH node.
    pool.sort((a, b) {
      final bySpeed = b.speed.compareTo(a.speed);
      if (bySpeed != 0) return bySpeed;
      final byDelay = a.delay.compareTo(b.delay);
      if (byDelay != 0) return byDelay;
      return a.tag.compareTo(b.tag);
    });
    return pool.first;
  }

  if (useQuality && pool.any((c) => c.measuredSpeed)) {
    pool.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      final byDelay = a.delay.compareTo(b.delay);
      if (byDelay != 0) return byDelay;
      return a.tag.compareTo(b.tag);
    });
    return pool.first;
  }

  pool.sort((a, b) {
    final byDelay = a.delay.compareTo(b.delay);
    if (byDelay != 0) return byDelay;
    final bySpeed = b.speed.compareTo(a.speed);
    if (bySpeed != 0) return bySpeed;
    return a.tag.compareTo(b.tag);
  });
  return pool.first;
}

/// Returns the current candidate record for [tag], or null when it is no
/// longer measured/allowed (for example a failed node or an unverified UDP
/// protocol on cellular).
AutoBestCandidate? autoCandidateForTag({
  required CoreAutoGroup? group,
  required String? tag,
  required Set<String> nodeTags,
  Map<String, int> downloadSpeeds = const {},
  Set<String> udpOnlyTags = const {},
  Set<String> sshTags = const {},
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
int? autoCandidateDelay(CoreAutoGroup? group, String? tag) {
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
  Set<String> sshTags = const {},
  bool force = false,
}) {
  if (current == null) return true;
  if (current.tag == best.tag) return false;
  final currentIsSsh = sshTags.contains(current.tag);
  final bestIsSsh = sshTags.contains(best.tag);
  // Reserve transitions are decided by fastestAutoCandidate (ordinary nodes
  // unavailable/slow, or SSH fallback no longer needed). Do not let a reserve
  // node's misleading low ping keep it selected against a working ordinary node.
  if (currentIsSsh != bestIsSsh) return true;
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

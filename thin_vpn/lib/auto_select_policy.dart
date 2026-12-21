import 'dart:math' as math;

import 'hiddify/generated/v2/hcore/hcore.pb.dart';

/// Delays at or above this value are Hiddify's failed/timed-out results.
const int autoBestMaxDelayMs = 60000;

typedef AutoBestCandidate = ({String tag, int delay});

/// Picks the measured, selectable node with the lowest URL-test delay.
///
/// The `lowest` group is the source of truth for both membership and delay:
/// hidden helper outbounds and groups are not selectable from the `select`
/// selector, so only its items whose tags are real [nodeTags] are considered.
AutoBestCandidate? fastestAutoCandidate({
  required OutboundGroup? group,
  required Set<String> nodeTags,
}) {
  if (group == null) return null;
  AutoBestCandidate? best;
  for (final item in group.items) {
    final tag = item.tag;
    final delay = item.urlTestDelay;
    if (!nodeTags.contains(tag)) continue;
    if (delay <= 0 || delay >= autoBestMaxDelayMs) continue;
    if (best == null || delay < best.delay) {
      best = (tag: tag, delay: delay);
    }
  }
  return best;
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

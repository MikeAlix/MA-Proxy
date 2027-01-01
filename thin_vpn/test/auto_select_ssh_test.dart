import 'package:flutter_test/flutter_test.dart';
import 'package:thin_vpn/auto_select_policy.dart';
import 'package:thin_vpn/core/core_contract.dart';

void main() {
  CoreAutoGroup group({
    int normalDelay = 80,
    int sshDelay = 40,
  }) => CoreAutoGroup(
    tag: 'lowest',
    items: [
      CoreGroupItem(tag: 'normal', urlTestDelay: normalDelay),
      CoreGroupItem(tag: 'ssh', urlTestDelay: sshDelay),
    ],
  );

  const nodeTags = {'normal', 'ssh'};
  const sshTags = {'ssh'};

  test('SSH stays out when an ordinary node is measured and fast', () {
    final best = fastestAutoCandidate(
      group: group(),
      nodeTags: nodeTags,
      downloadSpeeds: {'normal': 2000000, 'ssh': 10000000},
      sshTags: sshTags,
      useQuality: true,
    );
    expect(best?.tag, 'normal');
  });

  test('SSH is chosen when no ordinary node works', () {
    final best = fastestAutoCandidate(
      group: CoreAutoGroup(
        tag: 'lowest',
        items: [
          CoreGroupItem(tag: 'normal', urlTestDelay: 0),
          CoreGroupItem(tag: 'ssh', urlTestDelay: 40),
        ],
      ),
      nodeTags: nodeTags,
      sshTags: sshTags,
      useQuality: true,
    );
    expect(best?.tag, 'ssh');
  });

  test('unmeasured ordinary node is not declared slow', () {
    final best = fastestAutoCandidate(
      group: group(),
      nodeTags: nodeTags,
      downloadSpeeds: {'ssh': 5000000},
      sshTags: sshTags,
      useQuality: true,
    );
    expect(best?.tag, 'normal');
  });

  test('existing SSH returns to ordinary when ordinary speed is unknown', () {
    final best = fastestAutoCandidate(
      group: group(),
      nodeTags: nodeTags,
      downloadSpeeds: {'ssh': 5000000},
      sshTags: sshTags,
      currentTag: 'ssh',
      useQuality: true,
    );
    expect(best?.tag, 'normal');
  });

  test('SSH fallback works when ordinary nodes are slow and SSH is faster', () {
    final best = fastestAutoCandidate(
      group: group(normalDelay: 80, sshDelay: 500),
      nodeTags: nodeTags,
      downloadSpeeds: {'normal': 200000, 'ssh': 500000},
      sshTags: sshTags,
      useQuality: true,
    );
    expect(best?.tag, 'ssh');
  });

  test('slow ordinary node stays when SSH is not clearly faster', () {
    final best = fastestAutoCandidate(
      group: group(),
      nodeTags: nodeTags,
      downloadSpeeds: {'normal': 200000, 'ssh': 250000},
      sshTags: sshTags,
      useQuality: true,
    );
    expect(best?.tag, 'normal');
  });

  test('existing SSH fallback stays while ordinary nodes remain slow', () {
    final best = fastestAutoCandidate(
      group: group(),
      nodeTags: nodeTags,
      downloadSpeeds: {'normal': 200000, 'ssh': 500000},
      sshTags: sshTags,
      currentTag: 'ssh',
      useQuality: true,
    );
    expect(best?.tag, 'ssh');
  });

  test('SSH hands back to ordinary node when its speed recovers', () {
    final g = group();
    final speeds = {'normal': 2000000, 'ssh': 500000};
    final best = fastestAutoCandidate(
      group: g,
      nodeTags: nodeTags,
      downloadSpeeds: speeds,
      sshTags: sshTags,
      currentTag: 'ssh',
      useQuality: true,
    );
    expect(best?.tag, 'normal');
    final current = autoCandidateForTag(
      group: g,
      tag: 'ssh',
      nodeTags: nodeTags,
      downloadSpeeds: speeds,
      sshTags: sshTags,
      useQuality: true,
    );
    expect(
      shouldSwitchAutoCandidate(
        current: current,
        best: best!,
        useQuality: true,
        sshTags: sshTags,
      ),
      isTrue,
    );
  });

  test('switching to SSH fallback is allowed even if its ping is worse', () {
    final g = group(normalDelay: 50, sshDelay: 500);
    final speeds = {'normal': 200000, 'ssh': 500000};
    final best = fastestAutoCandidate(
      group: g,
      nodeTags: nodeTags,
      downloadSpeeds: speeds,
      sshTags: sshTags,
      currentTag: 'normal',
      useQuality: true,
    );
    expect(best?.tag, 'ssh');
    final current = autoCandidateForTag(
      group: g,
      tag: 'normal',
      nodeTags: nodeTags,
      downloadSpeeds: speeds,
      useQuality: true,
    );
    expect(
      shouldSwitchAutoCandidate(
        current: current,
        best: best!,
        useQuality: true,
        sshTags: sshTags,
      ),
      isTrue,
    );
  });

  test('protocol rotation prefers the selected ordinary protocol', () {
    final group = CoreAutoGroup(
      tag: 'lowest',
      items: [
        CoreGroupItem(tag: 'mieru', urlTestDelay: 40),
        CoreGroupItem(tag: 'hys', urlTestDelay: 80),
      ],
    );
    final best = fastestAutoCandidate(
      group: group,
      nodeTags: {'mieru', 'hys'},
      downloadSpeeds: {'mieru': 3000000, 'hys': 1000000},
      preferredTags: {'hys'},
      useQuality: true,
    );
    expect(best?.tag, 'hys');
  });

  test('dead preferred protocol falls back to the normal pool', () {
    final group = CoreAutoGroup(
      tag: 'lowest',
      items: [
        CoreGroupItem(tag: 'mieru', urlTestDelay: 40),
        CoreGroupItem(tag: 'hys', urlTestDelay: 0),
      ],
    );
    final best = fastestAutoCandidate(
      group: group,
      nodeTags: {'mieru', 'hys'},
      downloadSpeeds: {'mieru': 3000000},
      preferredTags: {'hys'},
      useQuality: true,
    );
    expect(best?.tag, 'mieru');
  });

  test('UDP classification distinguishes Mieru TCP and UDP variants', () {
    expect(
      isUdpOnlyNode(type: 'mieru', name: 'mieru-adman-swapl-udp'),
      isTrue,
    );
    expect(
      isUdpOnlyNode(type: 'mieru', name: 'mieru-adman-swapl-tcp'),
      isFalse,
    );
    expect(isUdpOnlyNode(type: 'hysteria2', name: 'hys2-node'), isTrue);
    expect(isUdpOnlyNode(type: 'awg', name: 'awg-node'), isTrue);
    expect(isUdpOnlyNode(type: 'ssh', name: 'ssh-udp'), isFalse);
  });
}

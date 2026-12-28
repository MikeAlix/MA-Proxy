import 'dart:io';

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thin_vpn/app_controller.dart';
import 'package:thin_vpn/app_paths.dart';
import 'package:thin_vpn/core/core_contract.dart';
import 'package:thin_vpn/core/hiddify/hiddify_models.dart';
import 'package:thin_vpn/hiddify/generated/v2/hcore/hcore.pb.dart';
import 'package:thin_vpn/settings.dart';

import 'support/fake_core_backend.dart';

void main() {
  test(
    'AppController can be constructed with an arbitrary CoreBackend',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'ma_proxy_core_abstract_',
      );
      addTearDown(() => dir.delete(recursive: true));
      final paths = await AppPaths.forDirectory(dir);
      final fake = FakeCoreBackend(paths);
      final controller = AppController(paths, coreBackend: fake);
      addTearDown(controller.dispose);

      expect(controller.engine, same(fake));
      expect(controller.engine, isA<CoreBackend>());
      expect(controller.engine.paths, same(paths));

      await controller.engine.selectNode('node-from-any-core');
      expect(fake.selectedNode, 'node-from-any-core');
      await controller.engine.applySettings(AppSettings());
      expect(fake.settingsApplied, 1);
    },
  );

  test(
    'Hiddify auto-group adapter hides lowest/balance/select group names',
    () {
      final group = hiddifyAutoGroup([
        OutboundGroup(
          tag: 'lowest',
          selected: 'node-a',
          items: [
            OutboundInfo(
              tag: 'node-a',
              type: 'anytls',
              urlTestDelay: 42,
              downloadSpeed: Int64(500000),
              downloadTesting: false,
              downloadQueued: false,
              downloadSpeedCached: true,
            ),
            OutboundInfo(tag: 'node-b', urlTestDelay: 0),
          ],
        ),
        OutboundGroup(tag: 'select', selected: 'lowest'),
      ]);

      expect(group.tag, 'lowest');
      expect(group.selectedTag, 'node-a');
      expect(group.items, hasLength(2));
      expect(group.items.first.tag, 'node-a');
      expect(group.items.first.type, 'anytls');
      expect(group.items.first.urlTestDelay, 42);
      expect(group.items.first.downloadSpeed, 500000);
      expect(group.items.first.downloadSpeedCached, isTrue);
    },
  );

  test('Hiddify auto-group adapter keeps the old selected fallback rules', () {
    final fallback = hiddifyAutoGroup([
      OutboundGroup(
        tag: 'lowest',
        selected: '',
        items: [OutboundInfo(tag: 'a')],
      ),
      OutboundGroup(tag: 'balance', selected: 'node-b', items: []),
      OutboundGroup(tag: 'select', selected: 'balance'),
    ]);
    expect(fallback.selectedTag, 'node-b');

    final direct = hiddifyAutoGroup([
      OutboundGroup(
        tag: 'lowest',
        selected: '',
        items: [OutboundInfo(tag: 'a')],
      ),
      OutboundGroup(tag: 'balance', selected: '', items: []),
      OutboundGroup(tag: 'select', selected: 'node-c'),
    ]);
    expect(direct.selectedTag, 'node-c');

    final autoGroupOnly = hiddifyAutoGroup([
      OutboundGroup(
        tag: 'lowest',
        selected: '',
        items: [OutboundInfo(tag: 'a')],
      ),
      OutboundGroup(tag: 'select', selected: 'lowest'),
    ]);
    expect(autoGroupOnly.selectedTag, isNull);
  });

  test('Hiddify state, start result and traffic map to neutral models', () {
    expect(hiddifyCoreState(CoreStates.STARTING), CoreState.starting);
    expect(hiddifyCoreState(CoreStates.HOT_RELOADING), CoreState.hotReloading);
    expect(
      hiddifyCoreState(CoreStates.NO_AVAILABLE_PROXIES),
      CoreState.noAvailableProxies,
    );
    expect(hiddifyCoreState(CoreStates.STOPPED), CoreState.stopped);

    final already = hiddifyStartResult(
      CoreInfoResponse(messageType: MessageType.ALREADY_STARTED),
    );
    expect(already.accepted, isTrue);
    expect(already.alreadyStarted, isTrue);

    final failed = hiddifyStartResult(
      CoreInfoResponse(messageType: MessageType.ERROR_READING_CONFIG),
    );
    expect(failed.accepted, isFalse);
    expect(failed.message, 'ERROR_READING_CONFIG');

    final traffic = hiddifyTraffic(
      SystemInfo(downlinkTotal: Int64(1234), uplinkTotal: Int64(5678)),
    );
    expect(traffic.downlinkTotal, 1234);
    expect(traffic.uplinkTotal, 5678);
  });
}

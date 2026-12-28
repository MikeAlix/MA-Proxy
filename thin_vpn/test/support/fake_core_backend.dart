import 'dart:async';

import 'package:thin_vpn/app_paths.dart';
import 'package:thin_vpn/core/core_contract.dart';
import 'package:thin_vpn/models.dart';
import 'package:thin_vpn/settings.dart';

/// Minimal in-memory [CoreBackend] used to prove the controller depends only
/// on the neutral contract, never on a concrete engine.
class FakeCoreBackend implements CoreBackend {
  FakeCoreBackend(this.paths);

  @override
  final AppPaths paths;

  final _exit = StreamController<void>.broadcast();
  final _status = StreamController<CoreStatus>.broadcast();
  final _groups = StreamController<CoreAutoGroup>.broadcast();
  final _traffic = StreamController<CoreTrafficInfo>.broadcast();

  bool started = false;
  bool process = false;
  bool shutDown = false;
  int settingsApplied = 0;
  String? selectedNode;
  int autoResets = 0;
  List<String> parsedContents = [];
  List<String> fetchedUrls = [];
  List<String> downloadedTags = [];
  List<String> urlTestedTags = [];
  List<String> startedProfileIds = [];

  @override
  Stream<void> get onExit => _exit.stream;

  @override
  List<String> get recentLogs => const [];

  @override
  bool get isStarted => started;

  @override
  bool get hasProcess => process;

  @override
  Future<void> ensureStarted() async {
    started = true;
    process = true;
  }

  @override
  Future<void> applySettings(AppSettings settings) async {
    settingsApplied++;
  }

  @override
  Future<CoreParsedProfile> parseContent(String content) async {
    parsedContents.add(content);
    return const CoreParsedProfile(outbounds: [], endpoints: []);
  }

  @override
  Future<CoreSubscription> fetchSubscription(String url) async {
    fetchedUrls.add(url);
    return const CoreSubscription(content: '');
  }

  @override
  Future<CoreStartResult> start(List<VpnProfile> profiles, String name) async {
    startedProfileIds = [for (final profile in profiles) profile.id];
    process = true;
    return CoreStartResult.ok;
  }

  @override
  Future<CoreStatus> stop() async {
    return const CoreStatus(CoreState.stopped);
  }

  @override
  Future<void> selectAuto() async {
    autoResets++;
    selectedNode = null;
  }

  @override
  Future<void> selectNode(String tag) async {
    selectedNode = tag;
  }

  @override
  Future<void> requestUrlTest(List<String> tags) async {
    urlTestedTags = List.of(tags);
  }

  @override
  Future<void> requestDownloadTest(String tag, {int size = 128 * 1024}) async {
    downloadedTags.add(tag);
  }

  @override
  Future<bool> ping({Duration timeout = const Duration(seconds: 6)}) async =>
      true;

  @override
  Stream<CoreStatus> watchCoreInfo() => _status.stream;

  @override
  Stream<CoreAutoGroup> watchAutoGroup() => _groups.stream;

  @override
  Stream<CoreTrafficInfo> watchSystemInfo() => _traffic.stream;

  void emitStatus(CoreStatus status) => _status.add(status);
  void emitGroup(CoreAutoGroup group) => _groups.add(group);
  void emitTraffic(CoreTrafficInfo info) => _traffic.add(info);
  void emitExit() => _exit.add(null);

  @override
  Future<void> shutdown() async {
    shutDown = true;
    started = false;
    process = false;
  }
}

import 'dart:async';

import '../app_paths.dart';
import '../models.dart';
import '../settings.dart';

/// Error raised by a core backend or by the controller around a core call.
class CoreException implements Exception {
  CoreException(this.message, [this.detail]);

  final String message;
  final String? detail;

  @override
  String toString() =>
      detail == null || detail!.isEmpty ? message : '$message: $detail';
}

/// Engine-independent core lifecycle state.
enum CoreState {
  starting,
  started,
  waiting,
  noAvailableProxies,
  hotReloading,
  stopping,
  stopped,
  unknown,
}

class CoreStatus {
  const CoreStatus(this.coreState, {this.message = ''});

  final CoreState coreState;
  final String message;
}

/// Result of a start request.  A backend that already runs may report
/// [accepted] with an `alreadyStarted` outcome instead of treating it as an error.
class CoreStartResult {
  const CoreStartResult({
    required this.accepted,
    this.alreadyStarted = false,
    this.message = '',
  });

  final bool accepted;
  final bool alreadyStarted;
  final String message;

  static const ok = CoreStartResult(accepted: true);
}

/// One selectable node in the automatic-candidate list.
///
/// These fields are the only probe information the controller needs.  How a
/// backend obtains them (URLL test, balancer, its own probe) is hidden behind
/// [CoreBackend].
class CoreGroupItem {
  const CoreGroupItem({
    required this.tag,
    this.type = '',
    this.urlTestDelay = 0,
    this.downloadSpeed = 0,
    this.downloadTesting = false,
    this.downloadQueued = false,
    this.downloadSpeedCached = false,
  });

  final String tag;
  final String type;
  final int urlTestDelay;
  final int downloadSpeed;
  final bool downloadTesting;
  final bool downloadQueued;
  final bool downloadSpeedCached;
}

/// Engine-independent snapshot of the automatic-selection candidates.
///
/// [selectedTag] is the node the backend currently considers selected for
/// automatic mode.  It lets the UI show an initial selection before MA Proxy's
/// own quality policy chooses a concrete node.
class CoreAutoGroup {
  const CoreAutoGroup({this.tag = '', required this.items, this.selectedTag});

  final String tag;
  final List<CoreGroupItem> items;
  final String? selectedTag;
}

class CoreTrafficInfo {
  const CoreTrafficInfo({
    required this.downlinkTotal,
    required this.uplinkTotal,
  });

  final int downlinkTotal;
  final int uplinkTotal;
}

class CoreParsedProfile {
  const CoreParsedProfile({required this.outbounds, required this.endpoints});

  final List<Map<String, dynamic>> outbounds;
  final List<Map<String, dynamic>> endpoints;
}

class CoreSubscription {
  const CoreSubscription({required this.content, this.title, this.via});

  final String content;
  final String? title;
  final String? via;
}

/// The only interface the application (controller/UI) uses to talk to a core.
///
/// Implementations own engine-specific formats, process/thread lifecycle,
/// protocol groups, probes and settings mapping.  A different core implements
/// this interface; the rest of MA Proxy does not change.
abstract interface class CoreBackend {
  AppPaths get paths;
  Stream<void> get onExit;
  List<String> get recentLogs;
  bool get isStarted;
  bool get hasProcess;

  /// Starts the backend transport without necessarily connecting a tunnel.
  Future<void> ensureStarted();

  /// Applies MA Proxy's own settings; the adapter translates them into its
  /// engine-specific configuration.
  Future<void> applySettings(AppSettings settings);

  Future<CoreParsedProfile> parseContent(String content);
  Future<CoreSubscription> fetchSubscription(String url);

  /// Starts a tunnel using the merged active profiles.  The adapter owns the
  /// engine's launch configuration format.
  Future<CoreStartResult> start(List<VpnProfile> profiles, String name);
  Future<CoreStatus> stop();

  /// Resets the backend's automatic selection to its automatic group.
  Future<void> selectAuto();

  /// Selects one concrete node tag from [VpnNode.internalTag].
  Future<void> selectNode(String tag);

  Future<void> requestUrlTest(List<String> tags);
  Future<void> requestDownloadTest(String tag, {int size = 128 * 1024});
  Future<bool> ping({Duration timeout = const Duration(seconds: 6)});

  Stream<CoreStatus> watchCoreInfo();
  Stream<CoreAutoGroup> watchAutoGroup();
  Stream<CoreTrafficInfo> watchSystemInfo();

  Future<void> shutdown();
}

/// Android-only operations the controller needs from an Android backend.
///
/// Other cores can implement this on Android without changing the controller.
abstract interface class AndroidCoreBackend implements CoreBackend {
  Future<bool> attachIfRunning();

  Future<void> configureAndroid({
    required bool perAppEnabled,
    required String perAppMode,
    required List<String> perAppPackages,
    required String language,
  });
}

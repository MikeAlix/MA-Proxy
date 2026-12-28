import '../../hiddify/generated/v2/hcore/hcore.pb.dart';
import '../core_contract.dart';

CoreState hiddifyCoreState(CoreStates state) {
  switch (state) {
    case CoreStates.STARTING:
      return CoreState.starting;
    case CoreStates.STARTED:
      return CoreState.started;
    case CoreStates.WAITING:
      return CoreState.waiting;
    case CoreStates.NO_AVAILABLE_PROXIES:
      return CoreState.noAvailableProxies;
    case CoreStates.HOT_RELOADING:
      return CoreState.hotReloading;
    case CoreStates.STOPPING:
      return CoreState.stopping;
    case CoreStates.STOPPED:
      return CoreState.stopped;
    default:
      return CoreState.unknown;
  }
}

CoreStatus hiddifyStatus(CoreInfoResponse response) =>
    CoreStatus(hiddifyCoreState(response.coreState), message: response.message);

CoreStartResult hiddifyStartResult(CoreInfoResponse response) {
  final accepted =
      response.messageType == MessageType.EMPTY ||
      response.messageType == MessageType.ALREADY_STARTED;
  final fallback = accepted ? '' : response.messageType.name;
  return CoreStartResult(
    accepted: accepted,
    alreadyStarted: response.messageType == MessageType.ALREADY_STARTED,
    message: response.message.isEmpty ? fallback : response.message,
  );
}

CoreTrafficInfo hiddifyTraffic(SystemInfo info) => CoreTrafficInfo(
  downlinkTotal: info.downlinkTotal.toInt(),
  uplinkTotal: info.uplinkTotal.toInt(),
);

CoreGroupItem _groupItem(OutboundInfo item) => CoreGroupItem(
  tag: item.tag,
  type: item.type,
  urlTestDelay: item.urlTestDelay,
  downloadSpeed: item.downloadSpeed.toInt(),
  downloadTesting: item.downloadTesting,
  downloadQueued: item.downloadQueued,
  downloadSpeedCached: item.downloadSpeedCached,
);

/// Converts Hiddify's group model into the one engine-neutral auto-candidate
/// snapshot the controller consumes.
///
/// Hiddify exposes a `lowest` balancer plus `balance`/`select` groups.  The
/// adapter resolves their selected node here, so no group names or protobuf
/// types leak into the application layer.
CoreAutoGroup hiddifyAutoGroup(Iterable<OutboundGroup> groups) {
  final byTag = <String, OutboundGroup>{
    for (final group in groups) group.tag: group,
  };
  final lowest = byTag['lowest'];
  final balance = byTag['balance'];
  final select = byTag['select'];
  final chosen = (lowest != null && lowest.items.isNotEmpty)
      ? lowest
      : (balance != null && balance.items.isNotEmpty ? balance : select);
  String? selected;
  if (lowest != null && lowest.selected.isNotEmpty) {
    selected = lowest.selected;
  } else if (balance != null && balance.selected.isNotEmpty) {
    selected = balance.selected;
  } else if (select != null &&
      select.selected.isNotEmpty &&
      select.selected != 'lowest' &&
      select.selected != 'balance') {
    selected = select.selected;
  }
  final items = <CoreGroupItem>[
    if (chosen != null)
      for (final item in chosen.items) _groupItem(item),
  ];
  return CoreAutoGroup(
    tag: chosen?.tag ?? 'auto',
    items: items,
    selectedTag: selected,
  );
}

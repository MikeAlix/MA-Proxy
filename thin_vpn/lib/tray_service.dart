import 'dart:async';

import 'package:tray_manager/legacy.dart';

import 'app_controller.dart';
import 'l10n.dart';

/// The system tray icon and its menu.
///
/// Closing the main window only hides it; the tray menu is the way to show it
/// again, toggle the VPN without opening the window, or really quit.
class TrayService with TrayListener {
  TrayService(
    this.controller, {
    required this.onShow,
    required this.onQuit,
  });

  final AppController controller;
  final Future<void> Function() onShow;
  final Future<void> Function() onQuit;

  bool _ready = false;
  String _signature = '';

  L get _l => L(languageFromCode(controller.settings.language));

  Future<void> init() async {
    controller.addListener(_onControllerChanged);
    trayManager.addListener(this);
    try {
      await trayManager.setIcon('assets/branding/tray.ico');
    } catch (_) {
      try {
        await trayManager.setIcon('assets/branding/icon-256.png');
      } catch (_) {
        // Without an icon the tray menu is unavailable, but the app itself
        // must still work.
      }
    }
    _ready = true;
    await _sync(force: true);
  }

  Future<void> dispose() async {
    _ready = false;
    controller.removeListener(_onControllerChanged);
    trayManager.removeListener(this);
    try {
      await trayManager.destroy();
    } catch (_) {}
  }

  void _onControllerChanged() {
    if (!_ready) return;
    unawaited(_sync());
  }

  Future<void> _sync({bool force = false}) async {
    final l = _l;
    final busy = controller.isBusy;
    final connected = controller.isConnected;
    final nodesEmpty = controller.nodes.isEmpty;
    final signature = [
      l.language.name,
      controller.status.name,
      nodesEmpty,
      controller.settings.autoStart,
    ].join('|');
    if (!force && signature == _signature) return;
    _signature = signature;

    final tooltip = busy
        ? l.trayTooltipBusy
        : connected
            ? l.trayTooltipConnected
            : l.trayTooltipDisconnected;
    final toggleLabel = connected
        ? l.trayDisconnect
        : controller.status == VpnStatus.connecting
            ? l.trayBusyConnect
            : controller.status == VpnStatus.disconnecting
                ? l.trayBusyDisconnect
                : l.trayConnect;
    try {
      await trayManager.setToolTip(tooltip);
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(
              key: 'show',
              label: l.trayShow,
              onClick: (_) => unawaited(onShow()),
            ),
            MenuItem.separator(),
            MenuItem(
              key: 'toggle',
              label: toggleLabel,
              disabled: busy || nodesEmpty,
              onClick: (_) => unawaited(_toggle()),
            ),
            MenuItem.separator(),
            MenuItem(
              key: 'quit',
              label: l.trayQuit,
              onClick: (_) => Timer.run(() => unawaited(onQuit())),
            ),
          ],
        ),
      );
    } catch (_) {
      // A tray failure must never break the main window.
    }
  }

  Future<void> _toggle() async {
    try {
      await controller.toggleConnection();
    } catch (_) {
      // Errors are shown in the main window; opening it shows the details.
    }
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(onShow());
  }

  @override
  void onTrayIconRightMouseDown() {
    // The 0.5.x idiom: the app opens the menu itself on a right click.
    try {
      unawaited(trayManager.popUpContextMenu());
    } catch (_) {}
  }
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../app_version.dart';
import '../l10n.dart';
import '../update_checker.dart';
import 'common.dart';
import 'dialogs.dart';
import 'theme.dart';

/// Home: brand header, quick actions, the hero Connect button, server
/// selection with the auto-best switch, and live traffic.
///
/// Everything the user needs for a daily connect/disconnect lives on this one
/// screen; the other tabs only refine choices.
class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onOpenServers,
  });

  final AppController controller;
  final VoidCallback onOpenServers;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l = L.of(context);
        return CenteredPage(
          child: ListView(
            key: const PageStorageKey<String>('home_scroll'),
            // Bottom 9 (not 10): with the 9.7 px gap under the traffic card
            // this keeps the whole Home content inside the 680 px viewport at
            // 425×762 with a literal zero scroll extent.
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 9),
            children: [
              _HomeHeader(controller: controller),
              const SizedBox(height: 12),
              _QuickActions(controller: controller),
              if (controller.isAndroid && !controller.androidBackgroundReady) ...[
                const SizedBox(height: 10),
                _AndroidBackgroundBanner(controller: controller),
              ],
              if (controller.lastError != null) ...[
                const SizedBox(height: 10),
                ErrorBanner(
                  message: controller.lastError!,
                  onDismiss: controller.clearLastError,
                ),
              ],
              if (controller.availableUpdate != null) ...[
                const SizedBox(height: 10),
                _UpdateBanner(controller: controller),
              ],
              if (controller.noAvailableProxies) ...[
                const SizedBox(height: 10),
                NoticeCard(
                  icon: Icons.wifi_tethering_error_rounded,
                  title: l.noAvailableTitle,
                  message: l.noAvailableMessage,
                ),
              ],
              const SizedBox(height: 10),
              _HeroCard(controller: controller),
              if (controller.autostartError != null) ...[
                const SizedBox(height: 10),
                NoticeCard(
                  icon: Icons.power_settings_new_rounded,
                  title: l.settingsAutoStart,
                  message: controller.autostartError!,
                ),
              ],
              const SizedBox(height: 8),
              _ServerCard(controller: controller, onOpenServers: onOpenServers),
              const SizedBox(height: 8),
              _TrafficCard(controller: controller),
            ],
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Header

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: BrandLockup(height: 52),
              ),
            ),
            const SizedBox(width: 8),
            ThemeToggleButton(controller: controller, size: 48, showLabel: true),
          ],
        ),
        const SizedBox(height: 7),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 18,
              height: 3,
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.brandHeaderLine,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 12.5,
                  height: 1.32,
                  fontWeight: FontWeight.w500,
                  color: AppColors.muted(dark),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final profiles = controller.store.profiles.length;
    return Row(
      children: [
        Expanded(
          child: _QuickChip(
            icon: Icons.add_rounded,
            label: l.addSubscription,
            tooltip: l.addSubscription,
            semanticLabel: l.addSubscription,
            tinted: true,
            onTap: () => showImportSheet(context, controller),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _QuickChip(
            icon: Icons.layers_rounded,
            label: l.manageSubscriptions,
            badge: profiles > 0 ? '$profiles' : null,
            tooltip: l.manageSubscriptions,
            semanticLabel: l.manageSubscriptions,
            onTap: () => showProfilesSheet(context, controller),
          ),
        ),
      ],
    );
  }
}

/// Quiet 30 px tonal chip used by the Home quick actions.  Both chips share
/// the exact same rendered height, horizontal padding, icon size and font, so
/// they line up precisely; the first is brand-tinted, the second neutral.
/// No gradient fill and no glow — just a soft tint and a 1 px border.
class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.tooltip,
    required this.semanticLabel,
    this.badge,
    this.tinted = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String tooltip;
  final String semanticLabel;
  final String? badge;
  final bool tinted;

  // Full-width quick actions: both buttons share the row width and are tall
  // enough to tap comfortably on Android.
  static const double chipHeight = 44;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final Color background;
    final Color border;
    final Color foreground;
    if (tinted) {
      background = AppColors.brandBlue.withValues(alpha: dark ? 0.20 : 0.11);
      border = AppColors.brandBlue.withValues(alpha: dark ? 0.44 : 0.30);
      foreground = AppColors.accent(dark);
    } else {
      background = dark ? const Color(0xFF101C46) : Colors.white;
      border = AppColors.borderStrong(dark);
      foreground = AppColors.text(dark);
    }
    final iconColor = AppColors.accent(dark);
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: onTap,
        borderRadius: 15,
        hoverScale: 1.03,
        pressScale: 0.96,
        hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.12 : 0.06),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.12),
        semanticLabel: semanticLabel,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: border),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          width: double.infinity,
          height: chipHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    fontWeight: tinted ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: 0.05,
                    height: 1.0,
                    color: foreground,
                  ),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 5),
                Container(
                  constraints: const BoxConstraints(minWidth: 17),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: AppColors.brandBlue.withValues(alpha: dark ? 0.28 : 0.12),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    badge!,
                    textAlign: TextAlign.center,
                    style: AppText.digits(
                      size: 9.5,
                      weight: FontWeight.w700,
                      color: AppColors.accent(dark),
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final info = controller.availableUpdate!;
    final tint = AppColors.accent(dark);
    final message = info.isPrivateUpdate
        ? l.settingsPrivateUpdatePrompt(info.version)
        : kIsPrivateBuild
        ? l.settingsPrivateUpdateNotice(info.version)
        : l.settingsUpdateAvailable(info.version);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 9),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: dark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: dark ? 0.34 : 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.system_update_rounded, size: 18, color: tint),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  l.settingsUpdateAvailableTitle,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text(dark),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 12,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: AppColors.muted(dark),
            ),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: SoftButton(
              label: info.isPrivateUpdate
                  ? l.settingsUpdateDownload
                  : l.settingsUpdateOpenRelease,
              icon: Icons.open_in_new_rounded,
              height: 32,
              fontSize: 11.5,
              iconSize: 14,
              onPressed: () => startUpdateDownload(info),
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact Android-only warning shown right above the hero while background
/// operation is not fully configured (battery exemption + notifications).
/// Never rendered on Windows (`isAndroid` is false there).
class _AndroidBackgroundBanner extends StatelessWidget {
  const _AndroidBackgroundBanner({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = AppColors.warning(dark);
    return Container(
      key: const ValueKey<String>('android-bg-banner'),
      padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
      decoration: BoxDecoration(
        color: dark ? tint.withValues(alpha: 0.10) : const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: dark ? 0.30 : 0.26)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tint.withValues(alpha: dark ? 0.20 : 0.16),
                ),
                child: Icon(Icons.battery_alert_rounded, size: 16, color: tint),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l.androidBgBannerTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    height: 1.22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text(dark),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Pressable(
                onTap: () => showAndroidBackgroundSetupDialog(context, controller),
                borderRadius: 10,
                hoverScale: 1.03,
                pressScale: 0.95,
                hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.14 : 0.07),
                splashColor: AppColors.brandBlue.withValues(alpha: 0.14),
                decoration: BoxDecoration(
                  color: AppColors.brandBlue.withValues(alpha: dark ? 0.22 : 0.11),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.brandBlue.withValues(alpha: dark ? 0.46 : 0.32)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: SizedBox(
                  height: 28,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 13, color: AppColors.accent(dark)),
                      const SizedBox(width: 4),
                      Text(
                        l.androidBgSetupAction,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          height: 1.0,
                          color: AppColors.accent(dark),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.only(left: 36, right: 4),
            child: Text(
              l.androidBgBannerBody,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11.5,
                height: 1.32,
                fontWeight: FontWeight.w500,
                color: AppColors.muted(dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Hero connection card

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final status = controller.status;
    final connected = status == VpnStatus.connected;
    final busy = controller.isBusy;
    final isError = status == VpnStatus.error;
    final statusColor = AppColors.statusColor(
      dark,
      connected: connected,
      busy: busy,
      error: isError,
    );
    final statusText = switch (status) {
      VpnStatus.connected => l.statusConnected,
      VpnStatus.connecting => l.statusConnecting,
      VpnStatus.disconnecting => l.statusDisconnecting,
      VpnStatus.error => l.statusError,
      VpnStatus.disconnected => l.statusDisconnected,
    };
    final node = controller.displayedNode;
    final hasStats = controller.activeProfiles.isNotEmpty || controller.nodes.isNotEmpty;
    final stats = hasStats
        ? l.activeStats(controller.activeProfiles.length, controller.nodes.length)
        : null;
    final label = busy
        ? (status == VpnStatus.connecting ? l.busyConnecting : l.busyDisconnecting)
        : connected
            ? l.disconnect
            : l.connect;
    final serverLine = node != null
        ? '${node.name} · ${node.protocol}'
        : (controller.nodes.isEmpty
            ? l.addSubscriptionOrKey
            : (controller.autoMode ? l.autoChooseOnConnect : l.chooseServerInList));

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: dark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF11214F), Color(0xFF0C173C), Color(0xFF0A1230)],
                stops: [0.0, 0.55, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFF8FAFF), Color(0xFFF3F7FF)],
                stops: [0.0, 0.55, 1.0],
              ),
        border: Border.all(color: dark ? const Color(0xFF2B4692) : const Color(0xFFDDE6FA)),
        boxShadow: dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.40),
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.16),
                  blurRadius: 44,
                  spreadRadius: -10,
                  offset: const Offset(0, 10),
                ),
              ]
            : [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.14),
                  blurRadius: 34,
                  offset: const Offset(0, 14),
                ),
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.06),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              left: -70,
              top: -90,
              child: IgnorePointer(
                child: _SoftGlow(
                  size: 240,
                  color: AppColors.brandBlue.withValues(alpha: dark ? 0.30 : 0.12),
                ),
              ),
            ),
            Positioned(
              right: -80,
              top: -50,
              child: IgnorePointer(
                child: _SoftGlow(
                  size: 220,
                  color: AppColors.brandViolet.withValues(alpha: dark ? 0.26 : 0.10),
                ),
              ),
            ),
            Positioned(
              left: 26,
              right: 26,
              top: 0,
              child: IgnorePointer(
                child: Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        dark ? AppColors.brandCyan.withValues(alpha: 0.75) : AppColors.brandBlue.withValues(alpha: 0.5),
                        dark ? AppColors.brandViolet.withValues(alpha: 0.7) : AppColors.brandViolet.withValues(alpha: 0.4),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.42, 0.68, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      _StatusPill(
                        label: statusText,
                        color: statusColor,
                        active: connected || busy,
                      ),
                      const SizedBox(width: 8),
                      if (stats != null)
                        Expanded(
                          child: Text(
                            stats,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted(dark),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _ConnectButton(
                    busy: busy,
                    connected: connected,
                    error: isError,
                    // A tap while connecting (including an auto-reconnect
                    // retry) cancels the attempt; only disconnecting is locked.
                    onPressed: status == VpnStatus.disconnecting
                        ? null
                        : () => runUiAction(context, controller.toggleConnection),
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.18),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                    child: Text(
                      label,
                      key: ValueKey<String>(label),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppText.displayFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                        color: AppColors.text(dark),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (controller.autoMode && node != null) ...[
                        Icon(Icons.auto_awesome_rounded, size: 13, color: AppColors.accent(dark)),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          serverLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppText.bodyFamily,
                            fontFamilyFallback: AppText.fallback,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted(dark),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoftGlow extends StatelessWidget {
  const _SoftGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.45),
              color.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.46, 1.0],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color, required this.active});

  final String label;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark
        ? Color.lerp(color, Colors.white, 0.22)!
        : Color.lerp(color, Colors.black, 0.14)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.15 : 0.10),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: color.withValues(alpha: dark ? 0.36 : 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PulsingDot(color: color, size: 7, active: active),
          const SizedBox(width: 7),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// The hero Connect button.
///
/// Layers, from back to front: two expanding pulse rings (connected only), a
/// rotating brand-gradient ring, and a 116 px gradient orb with a deep centre
/// vignette, a glass highlight, glow shadows and a white power glyph.  The
/// button scales slightly on hover and presses in; while busy the ring turns
/// into a rotating comet arc and the glyph becomes a spinner.
class _ConnectButton extends StatefulWidget {
  const _ConnectButton({
    required this.busy,
    required this.connected,
    required this.error,
    required this.onPressed,
  });

  final bool busy;
  final bool connected;
  final bool error;
  final VoidCallback? onPressed;

  @override
  State<_ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<_ConnectButton> with TickerProviderStateMixin {
  late final AnimationController _rotate;
  late final AnimationController _pulse;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _rotate = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _syncAnimations();
  }

  @override
  void didUpdateWidget(covariant _ConnectButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.busy != widget.busy || oldWidget.connected != widget.connected) {
      _syncAnimations();
    }
  }

  void _syncAnimations() {
    if (widget.busy) {
      _rotate.duration = const Duration(milliseconds: 1150);
      if (!_rotate.isAnimating) _rotate.repeat();
    } else if (widget.connected) {
      _rotate.duration = const Duration(milliseconds: 9000);
      if (!_rotate.isAnimating) _rotate.repeat();
    } else {
      _rotate.stop();
      _rotate.value = 0;
    }
    if (widget.connected) {
      if (!_pulse.isAnimating) _pulse.repeat();
    } else {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _rotate.dispose();
    _pulse.dispose();
    super.dispose();
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final enabled = widget.onPressed != null;
    final cursor = enabled ? SystemMouseCursors.click : SystemMouseCursors.basic;
    final scale = !enabled
        ? 1.0
        : _pressed
            ? 0.93
            : _hovered
                ? 1.045
                : 1.0;

    final ring = SizedBox(
      width: 150,
      height: 150,
      child: AnimatedBuilder(
        animation: _rotate,
        builder: (context, _) => CustomPaint(
          painter: _HeroRingPainter(
            turns: _rotate.value,
            busy: widget.busy,
            error: widget.error,
            dim: !widget.connected && !widget.busy && !widget.error,
          ),
        ),
      ),
    );

    final pulses = AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        if (!widget.connected) return const SizedBox.shrink();
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            for (final phase in const [0.0, 0.5])
              _PulseRing(progress: (_pulse.value + phase) % 1.0),
          ],
        );
      },
    );

    final orb = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      width: 116,
      height: 116,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withValues(alpha: _hovered ? 0.66 : 0.50),
            blurRadius: _hovered ? 40 : 30,
            spreadRadius: _hovered ? 3 : 1,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: AppColors.brandCyan.withValues(alpha: widget.connected ? 0.34 : 0.20),
            blurRadius: 58,
            spreadRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: AppColors.brandGradientDiagonal,
          ),
          child: InkWell(
            onTap: widget.onPressed,
            mouseCursor: cursor,
            customBorder: const CircleBorder(),
            hoverColor: Colors.white.withValues(alpha: 0.08),
            splashColor: Colors.white.withValues(alpha: 0.22),
            highlightColor: Colors.transparent,
            child: Stack(
              children: [
                // Deep centre vignette lifts the white glyph off the cyan band.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(0, 0.1),
                          radius: 0.82,
                          colors: [
                            const Color(0x99061238),
                            const Color(0x4D061238),
                            const Color(0x00061238),
                          ],
                          stops: const [0.0, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),
                // Glass highlight in the upper-left.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white.withValues(alpha: 0.32),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                          stops: const [0.0, 0.52],
                        ),
                      ),
                    ),
                  ),
                ),
                // Thin inner rim.
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1.2),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: widget.busy
                      ? SizedBox(
                          width: 38,
                          height: 38,
                          child: CircularProgressIndicator(
                            strokeWidth: 3.4,
                            strokeCap: StrokeCap.round,
                            color: Colors.white,
                            backgroundColor: Colors.white.withValues(alpha: 0.24),
                          ),
                        )
                      : Icon(
                          Icons.power_settings_new_rounded,
                          size: 48,
                          color: Colors.white,
                          shadows: const [
                            Shadow(color: Color(0xAA001540), blurRadius: 14, offset: Offset(0, 4)),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: widget.connected ? l.disconnectVpn : l.connectVpn,
      child: SizedBox(
        width: 168,
        height: 150,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            pulses,
            ring,
            MouseRegion(
              cursor: cursor,
              onEnter: enabled ? (_) => _setHovered(true) : null,
              onExit: enabled
                  ? (_) {
                      _setHovered(false);
                      _setPressed(false);
                    }
                  : null,
              child: Listener(
                onPointerDown: enabled ? (_) => _setPressed(true) : null,
                onPointerUp: enabled ? (_) => _setPressed(false) : null,
                onPointerCancel: enabled ? (_) => _setPressed(false) : null,
                child: AnimatedScale(
                  scale: scale,
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutCubic,
                  child: orb,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PulseRing extends StatelessWidget {
  const _PulseRing({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    final size = 150 + 56 * t;
    final opacity = (1 - t) * 0.5;
    return IgnorePointer(
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.brandCyan.withValues(alpha: 0.9),
              width: 1.6,
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroRingPainter extends CustomPainter {
  const _HeroRingPainter({
    required this.turns,
    required this.busy,
    required this.error,
    required this.dim,
  });

  final double turns;
  final bool busy;
  final bool error;
  final bool dim;

  static const _stroke = 3.4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.shortestSide / 2 - _stroke / 2 - 1.5;
    final rotation = turns * 2 * math.pi;
    final colors = error
        ? const [
            Color(0xFFFF6B7A),
            Color(0xFFFFA36B),
            Color(0xFFFF6B7A),
            Color(0xFFFF6B7A),
          ]
        : const [
            AppColors.brandBlue,
            AppColors.brandCyan,
            AppColors.brandViolet,
            AppColors.brandBlue,
          ];
    const stops = [0.0, 0.36, 0.72, 1.0];
    final alpha = dim ? 0.62 : 1.0;
    final shader = SweepGradient(
      colors: [for (final c in colors) c.withValues(alpha: alpha)],
      stops: stops,
      transform: GradientRotation(rotation - math.pi / 2),
    ).createShader(rect);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true
      ..shader = shader;

    if (busy) {
      final base = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke
        ..isAntiAlias = true
        ..color = (error ? AppColors.danger(true) : AppColors.brandBlue).withValues(alpha: 0.22);
      canvas.drawCircle(center, radius, base);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        rotation - math.pi / 2,
        0.34 * 2 * math.pi,
        false,
        paint,
      );
    } else {
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _HeroRingPainter oldDelegate) =>
      oldDelegate.turns != turns ||
      oldDelegate.busy != busy ||
      oldDelegate.error != error ||
      oldDelegate.dim != dim;
}

// -----------------------------------------------------------------------------
// Server selection

class _ServerCard extends StatelessWidget {
  const _ServerCard({required this.controller, required this.onOpenServers});

  final AppController controller;
  final VoidCallback onOpenServers;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final node = controller.displayedNode;
    final hasNodes = controller.nodes.isNotEmpty;
    final autoMode = controller.autoMode;
    final autoSelect = controller.settings.autoSelect;
    final delay = node == null ? null : controller.delayFor(node.internalTag);

    final String title;
    final String subtitle;
    if (node == null) {
      if (!hasNodes) {
        title = l.serversNotAdded;
        subtitle = l.addSubscriptionOrKey;
      } else if (autoMode) {
        title = l.autoBestTitle;
        subtitle = l.autoChooseOnConnect;
      } else {
        title = l.serverNotChosen;
        subtitle = l.chooseServerInList;
      }
    } else if (autoMode) {
      title = l.autoBestTitle;
      subtitle = '${node.name} · ${node.protocol}';
    } else {
      title = node.name;
      subtitle = '${node.sourceName} · ${node.protocol}';
    }

    return SectionCard(
      padding: EdgeInsets.zero,
      radius: 22,
      child: Column(
        children: [
          Pressable(
            onTap: onOpenServers,
            borderRadius: 22,
            hoverScale: 1.0,
            pressScale: 0.995,
            hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
            splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
            padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
            child: Row(
              children: [
                GradientIconTile(
                  autoMode ? Icons.auto_awesome_rounded : (hasNodes ? Icons.dns_rounded : Icons.add_link_rounded),
                  size: 42,
                  radius: 13,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.1,
                          color: AppColors.text(dark),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.muted(dark),
                        ),
                      ),
                    ],
                  ),
                ),
                if (delay != null) ...[
                  const SizedBox(width: 8),
                  DelayBadge(delay),
                ],
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.muted(dark)),
              ],
            ),
          ),
          if (hasNodes) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Divider(height: 1, color: AppColors.border(dark)),
            ),
            Pressable(
              onTap: autoSelect
                  ? () => runUiAction(context, controller.selectAuto)
                  : null,
              borderRadius: 22,
              hoverScale: 1.0,
              pressScale: 0.995,
              hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
              splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
              padding: const EdgeInsets.fromLTRB(14, 5, 10, 5),
              child: Row(
                children: [
                  Icon(
                    Icons.bolt_rounded,
                    size: 19,
                    color: autoSelect ? AppColors.accent(dark) : AppColors.faint(dark),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l.autoSelectSwitchLabel,
                          style: TextStyle(
                            fontFamily: AppText.bodyFamily,
                            fontFamilyFallback: AppText.fallback,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text(dark),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          autoSelect
                              ? (autoMode ? l.autoBestSubtitle : l.autoBestTapToEnable)
                              : l.autoBestOffSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppText.bodyFamily,
                            fontFamilyFallback: AppText.fallback,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.muted(dark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: autoSelect,
                    onChanged: (value) => runUiAction(
                      context,
                      () => controller.setAutoSelect(value),
                    ),
                    mouseCursor: SystemMouseCursors.click,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Traffic

/// Calm, graph-free traffic card: two metrics (download / upload) with the
/// current channel speed and session totals.  The controller publishes a new
/// snapshot every two seconds; the numbers ease towards the new values over
/// 320 ms and there are no graphs or hover tips.
class _TrafficCard extends StatelessWidget {
  const _TrafficCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final info = controller.systemInfo;
    final connected = controller.status == VpnStatus.connected;
    final showMetrics = info != null || connected;
    final downloadColor = dark ? const Color(0xFF3EDCFF) : const Color(0xFF0E8FB8);
    final uploadColor = dark ? const Color(0xFFA78BFF) : const Color(0xFF6B4EE6);

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(16, 11, 16, 13),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GradientIconTile(Icons.monitor_heart_outlined, size: 30, radius: 10),
                  const SizedBox(width: 9),
                  Text(
                    l.trafficTitle,
                    style: TextStyle(
                      fontFamily: AppText.displayFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      color: AppColors.text(dark),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              if (connected)
                Container(
                  padding: const EdgeInsets.fromLTRB(7, 3.5, 9, 3.5),
                  decoration: BoxDecoration(
                    color: AppColors.success(dark).withValues(alpha: dark ? 0.14 : 0.10),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusDot(AppColors.success(dark), size: 6),
                      const SizedBox(width: 5),
                      Text(
                        l.trafficLive,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: AppColors.success(dark),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          if (!showMetrics)
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.brandBlue.withValues(alpha: dark ? 0.16 : 0.09),
                  ),
                  child: Icon(Icons.bolt_rounded, size: 17, color: AppColors.accent(dark)),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    l.trafficIdle,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 12,
                      height: 1.36,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted(dark),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _TrafficMetric(
                    label: l.trafficDownload,
                    icon: Icons.south_rounded,
                    color: downloadColor,
                    speed: controller.downlinkSpeed,
                    total: info?.downlinkTotal.toInt() ?? 0,
                  ),
                ),
                Container(
                  width: 1,
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: AppColors.border(dark),
                ),
                Expanded(
                  child: _TrafficMetric(
                    label: l.trafficUpload,
                    icon: Icons.north_rounded,
                    color: uploadColor,
                    speed: controller.uplinkSpeed,
                    total: info?.uplinkTotal.toInt() ?? 0,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TrafficMetric extends StatelessWidget {
  const _TrafficMetric({
    required this.label,
    required this.icon,
    required this.color,
    required this.speed,
    required this.total,
  });

  final String label;
  final IconData icon;
  final Color color;
  final int speed;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: dark ? 0.17 : 0.12),
              ),
              child: Icon(icon, size: 12, color: dark ? color : Color.lerp(color, Colors.black, 0.12)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted(dark),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _AnimatedValue(
          value: speed.toDouble(),
          format: (value) => formatSpeed(value.round(), l),
          style: AppText.digits(
            size: 21,
            weight: FontWeight.w700,
            color: AppColors.text(dark),
            letterSpacing: -0.4,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 2),
        _AnimatedValue(
          value: total.toDouble(),
          format: (value) => l.trafficTotal(formatBytes(value.round(), l)),
          style: TextStyle(
            fontFamily: AppText.bodyFamily,
            fontFamilyFallback: AppText.fallback,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.faint(dark),
          ),
        ),
      ],
    );
  }
}

/// Tweens a formatted number towards [value] only when [value] changes.
///
/// The controller publishes speeds/totals every two seconds, so this performs
/// a short 320 ms ease-out step per snapshot and stays still in between.
/// Rebuilds with the same value do not restart the tween or snap back to zero;
/// the very first snapshot eases from 0 Б/с to the real value.
class _AnimatedValue extends StatelessWidget {
  const _AnimatedValue({
    required this.value,
    required this.format,
    required this.style,
  });

  final double value;
  final String Function(double) format;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(format(animated), maxLines: 1, style: style),
      ),
    );
  }
}

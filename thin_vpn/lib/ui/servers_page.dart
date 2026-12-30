import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../l10n.dart';
import '../models.dart';
import 'common.dart';
import 'dialogs.dart';
import 'theme.dart';

/// Servers: auto-best toggle, protocol filters, search and the node list of all
/// active subscriptions.  State (filter, query, scroll) survives tab switches.
class ServersPage extends StatefulWidget {
  const ServersPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ServersPage> createState() => _ServersPageState();
}

class _ServersPageState extends State<ServersPage> with AutomaticKeepAliveClientMixin {
  final TextEditingController _search = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _search.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _search.clear();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l = L.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final nodes = controller.nodes;
        final query = _search.text.trim().toLowerCase();
        final visible = nodes.where((node) {
          if (query.isEmpty) return true;
          return node.name.toLowerCase().contains(query) ||
              node.sourceName.toLowerCase().contains(query) ||
              node.protocol.toLowerCase().contains(query);
        }).toList();
        final groups = <_NodeGroup>[];
        for (final profile in controller.activeProfiles) {
          final groupNodes = visible
              .where((node) => node.profileId == profile.id)
              .toList();
          if (groupNodes.isNotEmpty) {
            groups.add(_NodeGroup(profile, groupNodes));
          }
        }

        return CenteredPage(
          child: CustomScrollView(
            key: const PageStorageKey<String>('servers_scroll'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: PageHeader(
                    icon: Icons.layers_rounded,
                    title: l.subscriptions,
                    subtitle: nodes.isEmpty
                        ? l.noServersAvailable
                        : l.serversSubtitle(nodes.length, controller.activeProfiles.length),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: SoftButton(
                          label: l.manageSubscriptions,
                          icon: Icons.layers_rounded,
                          badge: controller.store.profiles.isNotEmpty
                              ? '${controller.store.profiles.length}'
                              : null,
                          expand: true,
                          height: 44,
                          onPressed: () =>
                              showProfilesSheet(context, controller),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SoftButton(
                          label: l.addSubscription,
                          icon: Icons.add_rounded,
                          expand: true,
                          height: 44,
                          onPressed: () => showImportSheet(context, controller),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (nodes.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyServers(controller: controller),
                )
              else ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(child: _AutoCard(controller: controller)),
                ),
                if (nodes.length > 10)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: TextField(
                        controller: _search,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.text(dark),
                        ),
                        cursorColor: AppColors.accent(dark),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: l.searchServer,
                          prefixIcon: const Icon(Icons.search_rounded, size: 19),
                          prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: _search.clear,
                                  mouseCursor: SystemMouseCursors.click,
                                  tooltip: l.clearSearch,
                                  icon: Icon(Icons.close_rounded, size: 17, color: AppColors.muted(dark)),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                ),
                          suffixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        ),
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            visible.isEmpty ? l.noServersFilter : l.chooseServer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              color: AppColors.muted(dark),
                            ),
                          ),
                        ),
                        if (visible.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            l.serversCount(visible.length),
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.faint(dark),
                            ),
                          ),
                        ],
                        const SizedBox(width: 8),
                        _PingButton(controller: controller),
                      ],
                    ),
                  ),
                ),
                if (visible.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                    sliver: SliverToBoxAdapter(
                      child: SectionCard(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                        child: Column(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.brandBlue.withValues(alpha: dark ? 0.16 : 0.09),
                              ),
                              child: Icon(Icons.search_off_rounded, size: 26, color: AppColors.accent(dark)),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l.noServersFilter,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: AppText.bodyFamily,
                                fontFamilyFallback: AppText.fallback,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.muted(dark),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SoftButton(
                              label: l.resetFilter,
                              icon: Icons.refresh_rounded,
                              onPressed: _resetFilters,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        for (final group in groups) ...[
                          _SubscriptionGroupHeader(
                            profile: group.profile,
                            nodeCount: group.nodes.length,
                          ),
                          for (final node in group.nodes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _NodeRow(
                                node: node,
                                selected: !controller.autoMode &&
                                    controller.manualNodeTag ==
                                        node.internalTag,
                                delay: controller.delayFor(node.internalTag),
                                onTap: () => runUiAction(
                                  context,
                                  () => controller.selectNode(node),
                                ),
                              ),
                            ),
                        ],
                      ]),
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Empty state

class _EmptyServers extends StatelessWidget {
  const _EmptyServers({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 136,
            height: 136,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 136,
                  height: 136,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.brandBlue.withValues(alpha: dark ? 0.30 : 0.14),
                        AppColors.brandViolet.withValues(alpha: dark ? 0.12 : 0.06),
                        AppColors.brandBlue.withValues(alpha: 0),
                      ],
                      stops: const [0.0, 0.55, 1.0],
                    ),
                  ),
                ),
                Container(
                  width: 98,
                  height: 98,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dark ? const Color(0xFF0E1A44) : Colors.white,
                    border: Border.all(color: AppColors.borderStrong(dark)),
                    boxShadow: [
                      BoxShadow(
                        color: dark ? Colors.black.withValues(alpha: 0.35) : AppColors.brandBlue.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Center(child: BrandIcon(size: 64)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l.serversEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppText.displayFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: AppColors.text(dark),
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              l.serversEmptyMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 12.5,
                height: 1.42,
                fontWeight: FontWeight.w500,
                color: AppColors.muted(dark),
              ),
            ),
          ),
          const SizedBox(height: 20),
          GradientButton(
            label: l.addSubscription,
            icon: Icons.add_rounded,
            onPressed: () => showImportSheet(context, controller),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Auto (best) card

class _AutoCard extends StatelessWidget {
  const _AutoCard({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final autoSelect = controller.settings.autoSelect;
    final selected = autoSelect && controller.autoMode;
    final subtitle = autoSelect
        ? (controller.autoMode ? l.autoBestSubtitle : l.autoBestTapToEnable)
        : l.autoBestOffSubtitle;

    return SectionCard(
      padding: EdgeInsets.zero,
      radius: 22,
      gradient: selected ? AppColors.tintGradient(dark, strength: 1.15) : null,
      borderColor: selected ? AppColors.brandBlue.withValues(alpha: dark ? 0.55 : 0.40) : null,
      child: Column(
        children: [
          Pressable(
            onTap: autoSelect
                ? () => runUiAction(context, controller.selectAuto)
                : null,
            borderRadius: 22,
            hoverScale: 1.0,
            pressScale: 0.995,
            hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
            splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                GradientIconTile(
                  Icons.auto_awesome_rounded,
                  size: 44,
                  radius: 14,
                  filled: selected,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              l.autoBestTitle,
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
                          ),
                          if (selected) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.check_circle_rounded, size: 17, color: AppColors.accent(dark)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 11.5,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                          color: AppColors.muted(dark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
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
          if (!autoSelect)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: NoticeCard(
                icon: Icons.info_outline_rounded,
                message: l.autoSelectHintOff,
                color: AppColors.accent(dark),
              ),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Subscription groups

class _NodeGroup {
  const _NodeGroup(this.profile, this.nodes);

  final VpnProfile profile;
  final List<VpnNode> nodes;
}

class _SubscriptionGroupHeader extends StatelessWidget {
  const _SubscriptionGroupHeader({
    required this.profile,
    required this.nodeCount,
  });

  final VpnProfile profile;
  final int nodeCount;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Row(
        children: [
          Icon(
            Icons.layers_rounded,
            size: 15,
            color: AppColors.accent(dark),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              profile.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.text(dark),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            l.serversCount(nodeCount),
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.faint(dark),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Manual ping check

/// Compact "Проверить пинг" pill.  Enabled only while connected; shows a
/// spinner and «Проверка…» while the core runs the URL test.
class _PingButton extends StatelessWidget {
  const _PingButton({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final testing = controller.isTestingPings;
    final connected = controller.status == VpnStatus.connected;
    final busy = controller.isBusy;
    final enabled = connected && !busy && !testing;
    final Color foreground;
    final Color? background;
    final Color border;
    if (testing) {
      foreground = AppColors.accent(dark);
      background = null;
      border = AppColors.brandBlue.withValues(alpha: dark ? 0.55 : 0.42);
    } else if (enabled) {
      foreground = AppColors.accent(dark);
      background = dark ? const Color(0xFF111D48) : Colors.white;
      border = AppColors.borderStrong(dark);
    } else {
      foreground = AppColors.faint(dark);
      background = dark ? const Color(0xFF0B1535) : const Color(0xFFF3F6FD);
      border = AppColors.border(dark);
    }
    final label = testing ? l.pingChecking : l.pingCheck;
    final tooltip = testing
        ? l.pingChecking
        : (enabled ? l.pingTooltip : l.errorPingNeedsConnection);
    return Tooltip(
      message: tooltip,
      child: Pressable(
        onTap: enabled
            ? () => runUiAction(context, controller.requestUrlTest)
            : null,
        borderRadius: 100,
        hoverScale: 1.03,
        pressScale: 0.95,
        hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.12 : 0.06),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.14),
        decoration: BoxDecoration(
          color: background,
          gradient: testing ? AppColors.tintGradient(dark, strength: 1.2) : null,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: border),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (testing)
              SizedBox(
                width: 13,
                height: 13,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  strokeCap: StrokeCap.round,
                  color: foreground,
                ),
              )
            else
              Icon(Icons.network_ping_rounded, size: 14, color: foreground),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.05,
                height: 1.1,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Node row

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.node,
    required this.selected,
    required this.delay,
    required this.onTap,
  });

  final VpnNode node;
  final bool selected;
  final int? delay;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(17);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: dark ? Colors.black.withValues(alpha: 0.26) : AppColors.brandBlue.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Pressable(
        onTap: onTap,
        borderRadius: 17,
        hoverScale: 1.0,
        pressScale: 0.995,
        hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.10 : 0.05),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.12),
        decoration: BoxDecoration(
          color: selected ? null : AppColors.card(dark),
          gradient: selected ? AppColors.tintGradient(dark, strength: 1.1) : null,
          borderRadius: radius,
          border: Border.all(
            color: selected
                ? AppColors.brandBlue.withValues(alpha: dark ? 0.62 : 0.48)
                : AppColors.border(dark),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 11, 10),
        child: Row(
          children: [
            ProtocolBadge(node.protocol, compact: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    node.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.05,
                      color: AppColors.text(dark),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.layers_outlined, size: 11, color: AppColors.faint(dark)),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          node.sourceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppText.bodyFamily,
                            fontFamilyFallback: AppText.fallback,
                            fontSize: 10.5,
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
            const SizedBox(width: 8),
            DelayBadge(delay),
            const SizedBox(width: 8),
            _SelectIndicator(selected: selected),
          ],
        ),
      ),
    );
  }
}

class _SelectIndicator extends StatelessWidget {
  const _SelectIndicator({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: selected ? AppColors.brandGradientDiagonal : null,
        color: selected ? null : AppColors.soft(dark),
        border: Border.all(
          color: selected ? Colors.white.withValues(alpha: 0.35) : AppColors.borderStrong(dark),
          width: selected ? 1.2 : 1.5,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.5),
                  blurRadius: 10,
                  spreadRadius: -1,
                ),
              ]
            : null,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: selected
            ? const Icon(Icons.check_rounded, key: ValueKey<bool>(true), size: 13, color: Colors.white)
            : const SizedBox.shrink(key: ValueKey<bool>(false)),
      ),
    );
  }
}

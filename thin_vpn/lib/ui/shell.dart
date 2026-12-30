import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../l10n.dart';
import 'common.dart';
import 'home_page.dart';
import 'servers_page.dart';
import 'settings_page.dart';
import 'theme.dart';

/// Root of the MA Proxy window: brand backdrop, animated pages and the
/// custom navigation (floating bottom bar on narrow windows, rail on ≥ 720).
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final PageController _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = <_NavItem>[
      _NavItem(label: l.navHome, icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
      _NavItem(label: l.navServers, icon: Icons.layers_outlined, activeIcon: Icons.layers_rounded),
      _NavItem(label: l.navSettings, icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded),
    ];
    final pages = <Widget>[
      HomePage(controller: controller, onOpenServers: () => _goTo(1)),
      ServersPage(controller: controller),
      SettingsPage(controller: controller),
    ];

    return Scaffold(
      backgroundColor: AppColors.bg(dark),
      body: Stack(
        children: [
          Positioned.fill(child: _BrandBackdrop(dark: dark)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 720;
                final pageView = PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    if (index != _index && mounted) setState(() => _index = index);
                  },
                  children: pages,
                );
                if (wide) {
                  return Row(
                    children: [
                      _NavRail(
                        items: items,
                        index: _index,
                        onSelect: _goTo,
                        controller: controller,
                      ),
                      Expanded(child: pageView),
                    ],
                  );
                }
                return Column(
                  children: [
                    Expanded(child: pageView),
                    _BottomNav(items: items, index: _index, onSelect: _goTo),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem({required this.label, required this.icon, required this.activeIcon});

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

// -----------------------------------------------------------------------------
// Background

/// Deep navy / airy gradient with a few soft brand glows.  Static on purpose:
/// it paints once and does not add per-frame cost while the page animates.
class _BrandBackdrop extends StatelessWidget {
  const _BrandBackdrop({required this.dark});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? const [Color(0xFF0A1234), Color(0xFF05091D), Color(0xFF040714)]
                  : const [Color(0xFFF8FAFF), Color(0xFFF1F5FF), Color(0xFFF4F7FF)],
              stops: const [0.0, 0.52, 1.0],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: -150,
                top: -170,
                child: _Glow(
                  size: 440,
                  color: AppColors.brandBlue.withValues(alpha: dark ? 0.36 : 0.17),
                ),
              ),
              Positioned(
                right: -140,
                top: -120,
                child: _Glow(
                  size: 380,
                  color: AppColors.brandViolet.withValues(alpha: dark ? 0.24 : 0.12),
                ),
              ),
              Positioned(
                right: -110,
                bottom: -150,
                child: _Glow(
                  size: 400,
                  color: AppColors.brandCyan.withValues(alpha: dark ? 0.14 : 0.10),
                ),
              ),
              Positioned(
                left: -120,
                bottom: -180,
                child: _Glow(
                  size: 380,
                  color: AppColors.brandViolet.withValues(alpha: dark ? 0.16 : 0.08),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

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
            stops: const [0.0, 0.48, 1.0],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Navigation

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.items, required this.index, required this.onSelect});

  final List<_NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.45) : AppColors.brandBlue.withValues(alpha: 0.14),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.25) : AppColors.brandBlue.withValues(alpha: 0.06),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0B1435) : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: dark ? const Color(0xFF243A72) : const Color(0xFFDCE5FA)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 3, right: i == items.length - 1 ? 0 : 3),
                    child: _NavButton(
                      item: items[i],
                      selected: i == index,
                      onTap: () => onSelect(i),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavRail extends StatelessWidget {
  const _NavRail({
    required this.items,
    required this.index,
    required this.onSelect,
    required this.controller,
  });

  final List<_NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
      child: Container(
        width: 88,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF0B1435) : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: dark ? const Color(0xFF243A72) : const Color(0xFFDCE5FA)),
          boxShadow: [
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.40) : AppColors.brandBlue.withValues(alpha: 0.12),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: [
            const SizedBox(height: 18),
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.brandBlue.withValues(alpha: dark ? 0.45 : 0.28),
                    blurRadius: 24,
                    spreadRadius: -2,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const BrandIcon(size: 54),
            ),
            const SizedBox(height: 22),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SizedBox(
                  width: 72,
                  height: 62,
                  child: _NavButton(
                    item: items[i],
                    selected: i == index,
                    onTap: () => onSelect(i),
                    rail: true,
                  ),
                ),
              ),
            const Spacer(),
            ThemeToggleButton(controller: controller, size: 40),
            const SizedBox(height: 14),
            Container(
              width: 26,
              height: 4,
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
    this.rail = false,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool rail;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = selected
        ? (dark ? Colors.white : const Color(0xFF1F52D6))
        : AppColors.muted(dark);
    final radius = BorderRadius.circular(16);
    return Pressable(
      onTap: onTap,
      borderRadius: 16,
      hoverScale: 1.0,
      pressScale: 0.95,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.10 : 0.05),
      splashColor: AppColors.brandBlue.withValues(alpha: dark ? 0.16 : 0.10),
      semanticLabel: item.label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        decoration: selected
            ? BoxDecoration(
                borderRadius: radius,
                gradient: AppColors.tintGradient(dark, strength: 1.2),
                border: Border.all(color: AppColors.brandBlue.withValues(alpha: dark ? 0.5 : 0.32)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.brandBlue.withValues(alpha: dark ? 0.24 : 0.14),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              )
            : BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: Colors.transparent),
              ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: Tween<double>(begin: 0.7, end: 1.0).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: Icon(
                selected ? item.activeIcon : item.icon,
                key: ValueKey<bool>(selected),
                size: rail ? 23 : 21,
                color: foreground,
              ),
            ),
            SizedBox(height: rail ? 4 : 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: 0.1,
                height: 1.15,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

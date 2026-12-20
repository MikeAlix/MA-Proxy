import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../app_controller.dart';
import '../android/android_apps.dart';
import '../android/android_bridge.dart';
import '../hiddify_settings.dart';
import '../l10n.dart';
import 'common.dart';
import 'dialogs.dart';
import 'theme.dart';

/// Settings: network (DNS, Russian domains), application (autostart, theme,
/// language), per-app allowlist and About.  Every label comes from [L].
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l = L.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final settings = controller.settings;
        final android = controller.isAndroid;
        // Windows: executable paths (process matching rules). Android: package
        // names (native VpnService allowlist).
        final perAppItems = android ? settings.perAppPackages : settings.perAppPaths;
        final currentDns = kDnsPresets.firstWhere(
          (preset) => preset.id == settings.dnsPreset,
          orElse: () => kDnsPresets.first,
        );
        final dnsSubtitle = settings.dnsPreset == 'custom'
            ? (settings.customDns.isEmpty ? l.settingsDnsCustomNotSet : settings.customDns)
            : currentDns.address;
        final domainSubtitle = settings.domainMode == 'allProxy'
            ? l.domainAllProxyShort
            : l.domainRuDirectShort;
        final autoUpdateSubtitle = _autoUpdateSubtitle(l, controller, settings);

        return CenteredPage(
          child: ListView(
            key: const PageStorageKey<String>('settings_scroll'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              PageHeader(
                icon: Icons.tune_rounded,
                title: l.settings,
                subtitle: l.settingsSubtitle,
              ),
              const SizedBox(height: 18),
              _SectionTitle(l.settingsNetwork),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _NavRow(
                      icon: Icons.dns_rounded,
                      title: l.settingsDnsLabel,
                      subtitle: dnsSubtitle,
                      onTap: () => showDnsDialog(context, controller),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    _NavRow(
                      icon: Icons.call_split_rounded,
                      title: l.settingsRussianDomains,
                      subtitle: domainSubtitle,
                      onTap: () => showDomainModeDialog(context, controller),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    _NavRow(
                      icon: Icons.sync_rounded,
                      title: l.settingsAutoUpdate,
                      subtitle: autoUpdateSubtitle,
                      onTap: () => showAutoUpdateDialog(context, controller),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l.settingsApplication),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (android) ...[
                      _AndroidBatteryCard(controller: controller),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Divider(height: 1, color: AppColors.border(dark)),
                      ),
                      _AndroidAlwaysOnCard(controller: controller),
                    ],
                    if (!android) Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 4),
                      child: Row(
                        children: [
                          const GradientIconTile(Icons.power_settings_new_rounded, size: 40, radius: 12),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l.settingsAutoStart,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppText.bodyFamily,
                                    fontFamilyFallback: AppText.fallback,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text(dark),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l.settingsAutoStartSubtitle,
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
                          const SizedBox(width: 8),
                          Switch(
                            value: settings.autoStart,
                            onChanged: (value) => runUiAction(
                              context,
                              () => controller.setAutoStart(value),
                            ),
                            mouseCursor: SystemMouseCursors.click,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ),
                    ),
                    if (!android) Padding(
                      padding: const EdgeInsets.fromLTRB(65, 0, 14, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(Icons.info_outline_rounded, size: 13, color: AppColors.faint(dark)),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l.settingsAutoStartTrayNote,
                              style: TextStyle(
                                fontFamily: AppText.bodyFamily,
                                fontFamilyFallback: AppText.fallback,
                                fontSize: 11,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted(dark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!android && controller.autostartError != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: _InlineError(message: controller.autostartError!),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const GradientIconTile(Icons.palette_outlined, size: 40, radius: 12),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  l.settingsTheme,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppText.bodyFamily,
                                    fontFamilyFallback: AppText.fallback,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text(dark),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _SegmentedControl<String>(
                            value: settings.themeMode,
                            onChanged: (value) => runUiAction(
                              context,
                              () => controller.setThemeMode(value),
                            ),
                            options: [
                              _SegmentOption<String>(
                                value: 'system',
                                label: l.themeSystemShort,
                                icon: Icons.brightness_auto_rounded,
                                tooltip: l.themeSystem,
                              ),
                              _SegmentOption<String>(
                                value: 'light',
                                label: l.themeLight,
                                icon: Icons.light_mode_rounded,
                                tooltip: l.themeLight,
                              ),
                              _SegmentOption<String>(
                                value: 'dark',
                                label: l.themeDark,
                                icon: Icons.dark_mode_rounded,
                                tooltip: l.themeDark,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const GradientIconTile(Icons.language_rounded, size: 40, radius: 12),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Text(
                                  l.settingsLanguage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppText.bodyFamily,
                                    fontFamilyFallback: AppText.fallback,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text(dark),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _SegmentedControl<String>(
                            value: settings.language,
                            onChanged: (value) => runUiAction(
                              context,
                              () => controller.setLanguage(value),
                            ),
                            options: [
                              _SegmentOption<String>(value: 'ru', label: l.languageRussian),
                              _SegmentOption<String>(value: 'en', label: l.languageEnglish),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l.settingsApps),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: GradientIconTile(Icons.apps_rounded, size: 40, radius: 12),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l.perAppTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: AppText.bodyFamily,
                                    fontFamilyFallback: AppText.fallback,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.text(dark),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  settings.domainMode == 'allProxy'
                                      ? l.perAppSubtitleAllProxy
                                      : l.perAppSubtitle,
                                  style: TextStyle(
                                    fontFamily: AppText.bodyFamily,
                                    fontFamilyFallback: AppText.fallback,
                                    fontSize: 11.5,
                                    height: 1.38,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.muted(dark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch(
                            value: settings.perAppEnabled,
                            onChanged: (value) => _togglePerApp(context, value),
                            mouseCursor: SystemMouseCursors.click,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ),
                    ),
                    if (settings.perAppEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Divider(height: 1, color: AppColors.border(dark)),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.perAppListTitle,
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
                            const SizedBox(width: 8),
                            Text(
                              l.appsCount(perAppItems.length),
                              style: AppText.digits(size: 10.5, weight: FontWeight.w600, color: AppColors.faint(dark)),
                            ),
                          ],
                        ),
                      ),
                      if (perAppItems.isEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                          child: NoticeCard(
                            icon: Icons.info_outline_rounded,
                            message: l.perAppNone,
                            color: AppColors.accent(dark),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 2),
                          child: Column(
                            children: [
                              for (final item in perAppItems)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: android
                                      ? _AndroidPerAppTile(package: item, controller: controller)
                                      : _PerAppTile(path: item, controller: controller),
                                ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                        child: SoftButton(
                          label: l.addApp,
                          icon: Icons.add_rounded,
                          onPressed: () => _addApps(context),
                          expand: true,
                          height: 40,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              _SectionTitle(l.settingsAbout),
              SectionCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      child: Column(
                        children: [
                          const _AboutBrandPanel(),
                          const SizedBox(height: 12),
                          Text(
                            l.aboutVersion,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              height: 1.35,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted(dark),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.aboutSubtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.15,
                              color: AppColors.accent(dark),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    if (!android)
                      Pressable(
                        onTap: () => _openDataFolder(context, controller.paths.dataDir.path),
                        borderRadius: 22,
                        hoverScale: 1.0,
                        pressScale: 0.995,
                        hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
                        splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
                        padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const GradientIconTile(Icons.folder_open_rounded, size: 40, radius: 12),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    l.openDataFolder,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppText.bodyFamily,
                                      fontFamilyFallback: AppText.fallback,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.text(dark),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l.openDataFolderSubtitle,
                                    style: TextStyle(
                                      fontFamily: AppText.bodyFamily,
                                      fontFamilyFallback: AppText.fallback,
                                      fontSize: 11.5,
                                      height: 1.32,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.muted(dark),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    controller.paths.dataDir.path,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppText.bodyFamily,
                                      fontFamilyFallback: AppText.fallback,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: 0.1,
                                      color: AppColors.faint(dark),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted(dark)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Interval plus a compact live status for the «Автопроверка подписок» row:
  /// «Каждый час · обновлено 05:23» / «… · проверка 06:00» / «… · ошибка».
  /// Without URL subscriptions only the interval is shown (details in dialog).
  static String _autoUpdateSubtitle(L l, AppController controller, AppSettings settings) {
    final base = l.autoUpdateInterval(settings.autoUpdateMinutes);
    final hasUrlSubs = controller.hasUrlSubscriptions;
    if (settings.autoUpdateMinutes <= 0 || !hasUrlSubs) return base;
    if (controller.autoUpdateRunning) {
      final at = controller.lastAutoUpdateCheckAt ?? DateTime.now();
      return '$base · ${l.autoUpdateCheckingAt(formatClock(at))}';
    }
    if ((controller.autoUpdateError ?? '').trim().isNotEmpty) {
      return '$base · ${l.autoUpdateErrorShort}';
    }
    final updated = controller.lastSubscriptionUpdateAt;
    if (updated != null) {
      return '$base · ${l.autoUpdateUpdatedAt(formatClock(updated))}';
    }
    final checked = controller.lastAutoUpdateCheckAt;
    if (checked != null) {
      return '$base · ${l.autoUpdateCheckedAt(formatClock(checked))}';
    }
    return base;
  }

  Future<void> _togglePerApp(BuildContext context, bool value) async {
    if (!value) {
      await runUiAction(context, () => controller.setPerAppEnabled(false));
      return;
    }
    final existing = controller.isAndroid
        ? controller.settings.perAppPackages
        : controller.settings.perAppPaths;
    if (existing.isEmpty) {
      await _addApps(context);
    } else {
      await runUiAction(context, () => controller.setPerAppEnabled(true));
    }
  }

  Future<void> _addApps(BuildContext context) async {
    final selected = await showAppPicker(context);
    if (selected == null || selected.isEmpty || !context.mounted) return;
    if (controller.isAndroid) {
      // Android: selected entries are package names, applied by MaVpnService's
      // native allowlist (addAllowedApplication).
      await runUiAction(context, () => controller.addPerAppPackages(selected));
    } else {
      await runUiAction(context, () => controller.addPerAppPaths(selected));
    }
  }

  Future<void> _openDataFolder(BuildContext context, String path) async {
    await runUiAction(context, () async {
      await Process.start('explorer.exe', [path]);
    });
  }
}

// -----------------------------------------------------------------------------
// Building blocks

/// About hero: the new transparent "MA Proxy" wordmark on a branded panel,
/// with «MAX ANONIM PROXY» tracked to exactly the same visible width.
class _AboutBrandPanel extends StatelessWidget {
  const _AboutBrandPanel();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: dark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF101E4E), Color(0xFF0B1539), Color(0xFF0A1230)],
                stops: [0.0, 0.55, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFF6F9FF), Color(0xFFEEF4FF)],
                stops: [0.0, 0.55, 1.0],
              ),
        border: Border.all(color: dark ? const Color(0xFF2B4692) : const Color(0xFFDDE6FA)),
        boxShadow: dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.32),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.13),
                  blurRadius: 34,
                  spreadRadius: -8,
                  offset: const Offset(0, 8),
                ),
              ]
            : [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.11),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: [
            Positioned(
              left: -60,
              top: -80,
              child: IgnorePointer(
                child: _PanelGlow(
                  size: 190,
                  color: AppColors.brandBlue.withValues(alpha: dark ? 0.30 : 0.12),
                ),
              ),
            ),
            Positioned(
              right: -70,
              bottom: -90,
              child: IgnorePointer(
                child: _PanelGlow(
                  size: 200,
                  color: AppColors.brandViolet.withValues(alpha: dark ? 0.24 : 0.10),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: 0,
              child: IgnorePointer(
                child: Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        dark ? AppColors.brandCyan.withValues(alpha: 0.70) : AppColors.brandBlue.withValues(alpha: 0.45),
                        dark ? AppColors.brandViolet.withValues(alpha: 0.65) : AppColors.brandViolet.withValues(alpha: 0.35),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.42, 0.68, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Keep the lockup at a comfortable size on wide windows and
                  // scale the motto with it so its tracking never degrades
                  // into sparse dots.
                  final lockWidth = constraints.maxWidth < 404
                      ? constraints.maxWidth
                      : 404.0;
                  final mottoSize = (lockWidth * 0.05).clamp(11.5, 17.5).toDouble();
                  final mottoGap = (lockWidth * 0.032).clamp(6.0, 11.0).toDouble();
                  return Center(
                    child: BrandLockup(
                      width: lockWidth,
                      mottoSize: mottoSize,
                      mottoGap: mottoGap,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelGlow extends StatelessWidget {
  const _PanelGlow({required this.size, required this.color});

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

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 13,
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.15,
              color: dark ? const Color(0xFF8FC2FF) : const Color(0xFF2A63E8),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Pressable(
      onTap: onTap,
      borderRadius: 22,
      hoverScale: 1.0,
      pressScale: 0.995,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
      splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
      padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
      child: Row(
        children: [
          GradientIconTile(icon, size: 40, radius: 12),
          const SizedBox(width: 11),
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
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text(dark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.muted(dark)),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = AppColors.danger(dark);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.error_outline_rounded, size: 15, color: color),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
                color: dark ? const Color(0xFFFFC9D1) : const Color(0xFF8A2333),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentOption<T> {
  const _SegmentOption({
    required this.value,
    required this.label,
    this.icon,
    this.tooltip,
  });

  final T value;
  final String label;
  final IconData? icon;
  final String? tooltip;
}

class _SegmentedControl<T> extends StatelessWidget {
  const _SegmentedControl({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<_SegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1332) : const Color(0xFFF1F5FF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border(dark)),
      ),
      child: Row(
        children: [
          for (final option in options)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  left: option == options.first ? 0 : 2,
                  right: option == options.last ? 0 : 2,
                ),
                child: _SegmentButton<T>(
                  option: option,
                  selected: option.value == value,
                  onTap: () => onChanged(option.value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  const _SegmentButton({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final _SegmentOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = selected
        ? (dark ? Colors.white : const Color(0xFF1F52D6))
        : AppColors.muted(dark);
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (option.icon != null) ...[
          Icon(option.icon, size: 15, color: foreground),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            option.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              letterSpacing: 0.05,
              color: foreground,
            ),
          ),
        ),
      ],
    );
    final button = Pressable(
      onTap: onTap,
      borderRadius: 10,
      hoverScale: 1.0,
      pressScale: 0.97,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.10 : 0.05),
      splashColor: AppColors.brandBlue.withValues(alpha: 0.12),
      decoration: selected
          ? BoxDecoration(
              gradient: AppColors.tintGradient(dark, strength: 1.25),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.brandBlue.withValues(alpha: dark ? 0.58 : 0.42)),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: dark ? 0.22 : 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            )
          : null,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
      child: content,
    );
    if (option.tooltip != null && option.tooltip != option.label) {
      return Tooltip(message: option.tooltip!, child: button);
    }
    return button;
  }
}

class _PerAppTile extends StatelessWidget {
  const _PerAppTile({required this.path, required this.controller});

  final String path;
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final fileName = p.basename(path);
    final accent = AppColors.appAccent(fileName);
    final letter = fileName.trim().isEmpty ? '•' : fileName.trim().characters.first.toUpperCase();
    final busy = controller.isBusy;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1332) : const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border(dark)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: accent.withValues(alpha: dark ? 0.40 : 0.26)),
            ),
            child: Text(
              letter,
              style: AppText.digits(
                size: 13,
                weight: FontWeight.w700,
                color: dark ? Color.lerp(accent, Colors.white, 0.45)! : Color.lerp(accent, Colors.black, 0.2)!,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text(dark),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  path,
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
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: busy
                ? null
                : () => runUiAction(
                      context,
                      () => controller.removePerAppPath(path),
                    ),
            mouseCursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
            tooltip: l.removeAppTooltip,
            icon: Icon(Icons.close_rounded, size: 17, color: busy ? AppColors.faint(dark) : AppColors.muted(dark)),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            style: IconButton.styleFrom(
              hoverColor: AppColors.danger(dark).withValues(alpha: dark ? 0.18 : 0.10),
            ),
          ),
        ],
      ),
    );
  }
}

/// Android-only background-reliability card: battery-optimization exemption
/// and notifications status with quick "allow" actions, shortcuts to the app
/// settings and the OEM background-activity/auto-start manager, and a short
/// universal hint (Xiaomi, Samsung, realme/OPPO and others).
/// Status is refreshed from the controller on start, on resume and after
/// every action.
class _AndroidBatteryCard extends StatefulWidget {
  const _AndroidBatteryCard({required this.controller});

  final AppController controller;

  @override
  State<_AndroidBatteryCard> createState() => _AndroidBatteryCardState();
}

class _AndroidBatteryCardState extends State<_AndroidBatteryCard> with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      await widget.controller.refreshAndroidPermissions();
    } catch (_) {
      // Best effort; the next resume retries.
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await widget.controller.refreshAndroidPermissions();
    } catch (_) {
      // Some OEMs do not expose a settings screen; status refreshes on resume.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _allowBattery() => _run(() async {
        final ignoring = widget.controller.androidBatteryExempt;
        if (ignoring) {
          await AndroidBridge.openBatteryOptimizationSettings();
        } else {
          final opened = await AndroidBridge.requestIgnoreBatteryOptimizations();
          if (!opened) await AndroidBridge.openBatteryOptimizationSettings();
        }
      });

  Future<void> _allowNotifications() => _run(() async {
        await AndroidBridge.openNotificationSettings();
      });

  Future<void> _openAppSettings() => _run(() async {
        await AndroidBridge.openAppDetailsSettings();
      });

  Future<void> _openAutoStart() => _run(() async {
        await AndroidBridge.openAutoStartSettings();
      });

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final controller = widget.controller;
    final batteryOk = controller.androidBatteryExempt;
    final notesOk = controller.androidNotificationsEnabled;
    final ready = controller.androidBackgroundReady;
    final readyColor = ready ? AppColors.success(dark) : AppColors.warning(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientIconTile(Icons.battery_saver_rounded, size: 40, radius: 12),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l.batteryTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.bodyFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text(dark),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            ready ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                            size: 13,
                            color: readyColor,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            ready ? l.androidBgReady : l.androidBgNotReady,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              height: 1.35,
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
          const SizedBox(height: 9),
          _AndroidStatusRow(
            icon: Icons.battery_saver_rounded,
            title: l.androidBatteryOptimization,
            ok: batteryOk,
            status: batteryOk ? l.androidAllowed : l.androidNotAllowed,
            trailing: batteryOk
                ? const _AndroidOkMark()
                : _AndroidMiniAction(
                    label: l.androidAllow,
                    tinted: true,
                    onTap: _busy ? null : _allowBattery,
                  ),
          ),
          const SizedBox(height: 6),
          _AndroidStatusRow(
            icon: Icons.notifications_active_rounded,
            title: l.androidNotifications,
            ok: notesOk,
            status: notesOk ? l.androidNotificationsAllowed : l.androidNotificationsDenied,
            trailing: notesOk
                ? const _AndroidOkMark()
                : _AndroidMiniAction(
                    label: l.androidAllow,
                    tinted: true,
                    onTap: _busy ? null : _allowNotifications,
                  ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 5,
            runSpacing: 6,
            children: [
              _AndroidMiniAction(
                label: l.androidAppSettings,
                onTap: _busy ? null : _openAppSettings,
              ),
              _AndroidMiniAction(
                label: l.androidAutoStartShort,
                onTap: _busy ? null : _openAutoStart,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(Icons.info_outline_rounded, size: 13, color: AppColors.faint(dark)),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l.androidBackgroundHintShort,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 11,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted(dark),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Android-only Always-on VPN block: shows whether the system Always-on VPN
/// for MA Proxy is enabled, explains that the system starts the VPN on boot
/// and network changes, that kill-switch is not supported, and opens the
/// system VPN settings.  The note warns that a system Always-on VPN may bring
/// the connection back after an in-app disconnect.
class _AndroidAlwaysOnCard extends StatefulWidget {
  const _AndroidAlwaysOnCard({required this.controller});

  final AppController controller;

  @override
  State<_AndroidAlwaysOnCard> createState() => _AndroidAlwaysOnCardState();
}

class _AndroidAlwaysOnCardState extends State<_AndroidAlwaysOnCard> with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    try {
      await widget.controller.refreshAndroidPermissions();
    } catch (_) {
      // Best effort; the next resume retries.
    }
  }

  Future<void> _openVpnSettings() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AndroidBridge.openVpnSettings();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      await widget.controller.refreshAndroidPermissions();
    } catch (_) {
      // Some OEMs do not expose the VPN settings screen; status refreshes on resume.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final on = widget.controller.androidAlwaysOnVpn;
    final statusColor = on ? AppColors.success(dark) : AppColors.muted(dark);
    final warning = AppColors.warning(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientIconTile(Icons.vpn_lock_rounded, size: 40, radius: 12),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l.androidAlwaysOnTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.bodyFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text(dark),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                          size: 13,
                          color: statusColor,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            on ? l.androidAlwaysOnOn : l.androidAlwaysOnOff,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _AndroidMiniAction(
                icon: Icons.settings_rounded,
                label: l.androidVpnSettings,
                tinted: true,
                onTap: _busy ? null : _openVpnSettings,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l.androidAlwaysOnDesc,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 11.5,
              height: 1.38,
              fontWeight: FontWeight.w500,
              color: AppColors.muted(dark),
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
            decoration: BoxDecoration(
              color: warning.withValues(alpha: dark ? 0.10 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: warning.withValues(alpha: dark ? 0.28 : 0.24)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(Icons.info_outline_rounded, size: 13, color: warning),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.androidAlwaysOnNote,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 11,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted(dark),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One status line inside the Android battery card: status icon, title,
/// colored status text and an optional action/check on the right.
class _AndroidStatusRow extends StatelessWidget {
  const _AndroidStatusRow({
    required this.icon,
    required this.title,
    required this.ok,
    required this.status,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final bool ok;
  final String status;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = ok ? AppColors.success(dark) : AppColors.danger(dark);
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: dark ? 0.16 : 0.11),
          ),
          child: Icon(ok ? Icons.check_rounded : Icons.error_outline_rounded, size: 14, color: color),
        ),
        const SizedBox(width: 8),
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
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.text(dark),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          trailing!,
        ],
      ],
    );
  }
}

class _AndroidOkMark extends StatelessWidget {
  const _AndroidOkMark();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.success(dark).withValues(alpha: dark ? 0.16 : 0.12),
      ),
      child: Icon(Icons.check_rounded, size: 16, color: AppColors.success(dark)),
    );
  }
}

/// Quiet 30 px action chip used in the Android battery card (allow / settings
/// shortcuts).  [tinted] marks the primary "allow" actions.
class _AndroidMiniAction extends StatelessWidget {
  const _AndroidMiniAction({
    required this.label,
    required this.onTap,
    this.icon,
    this.tinted = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;
    final fg = enabled ? AppColors.accent(dark) : AppColors.faint(dark);
    return Pressable(
      onTap: onTap,
      borderRadius: 10,
      hoverScale: 1.03,
      pressScale: 0.95,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.14 : 0.07),
      splashColor: AppColors.brandBlue.withValues(alpha: 0.14),
      decoration: BoxDecoration(
        color: tinted
            ? AppColors.brandBlue.withValues(alpha: dark ? 0.22 : 0.11)
            : (dark ? const Color(0xFF111D48) : Colors.white),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: tinted
              ? AppColors.brandBlue.withValues(alpha: dark ? 0.46 : 0.32)
              : AppColors.borderStrong(dark),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 7),
      child: SizedBox(
        height: 28,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                height: 1.0,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Android per-app allowlist tile: shows the app label and package name, and
/// removes the package from `AppSettings.perAppPackages`.
class _AndroidPerAppTile extends StatefulWidget {
  const _AndroidPerAppTile({required this.package, required this.controller});

  final String package;
  final AppController controller;

  @override
  State<_AndroidPerAppTile> createState() => _AndroidPerAppTileState();
}

class _AndroidPerAppTileState extends State<_AndroidPerAppTile> {
  String? _label;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _AndroidPerAppTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.package != widget.package) _load();
  }

  Future<void> _load() async {
    if (AndroidApps.labelFor(widget.package) != widget.package) {
      if (mounted) setState(() => _label = AndroidApps.labelFor(widget.package));
      return;
    }
    try {
      await AndroidApps.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _label = AndroidApps.labelFor(widget.package));
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = _label ?? AndroidApps.labelFor(widget.package);
    final accent = AppColors.appAccent(label);
    final letter = label.trim().isEmpty ? '•' : label.trim().characters.first.toUpperCase();
    final busy = widget.controller.isBusy;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 4, 7),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0A1332) : const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border(dark)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: dark ? 0.22 : 0.14),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: accent.withValues(alpha: dark ? 0.40 : 0.26)),
            ),
            child: Text(
              letter,
              style: AppText.digits(
                size: 13,
                weight: FontWeight.w700,
                color: dark ? Color.lerp(accent, Colors.white, 0.45)! : Color.lerp(accent, Colors.black, 0.2)!,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text(dark),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  widget.package,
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
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            onPressed: busy
                ? null
                : () => runUiAction(
                      context,
                      () => widget.controller.removePerAppPackage(widget.package),
                    ),
            mouseCursor: busy ? SystemMouseCursors.basic : SystemMouseCursors.click,
            tooltip: l.removeAppTooltip,
            icon: Icon(Icons.close_rounded, size: 17, color: busy ? AppColors.faint(dark) : AppColors.muted(dark)),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            style: IconButton.styleFrom(
              hoverColor: AppColors.danger(dark).withValues(alpha: dark ? 0.18 : 0.10),
            ),
          ),
        ],
      ),
    );
  }
}

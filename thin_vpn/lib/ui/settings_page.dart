import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../app_controller.dart';
import '../app_version.dart';
import '../android/android_apps.dart';
import '../android/android_bridge.dart';
import '../settings.dart';
import '../l10n.dart';
import '../update_checker.dart';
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
        final perAppItems = android
            ? settings.perAppPackages
            : settings.perAppPaths;
        final currentDns = kDnsPresets.firstWhere(
          (preset) => preset.id == settings.dnsPreset,
          orElse: () => kDnsPresets.first,
        );
        final dnsSubtitle = settings.dnsPreset == 'custom'
            ? (settings.customDns.isEmpty
                  ? l.settingsDnsCustomNotSet
                  : settings.customDns)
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
                      icon: Icons.swap_horiz_rounded,
                      title: l.settingsProtocolRotation,
                      subtitle: l.protocolRotationValue(
                        settings.protocolRotationHours,
                      ),
                      onTap: () =>
                          showProtocolRotationDialog(context, controller),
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
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Divider(height: 1, color: AppColors.border(dark)),
                    ),
                    _NavRow(
                      icon: Icons.monitor_heart_rounded,
                      title: l.settingsDiagnostics,
                      subtitle: l.settingsDiagnosticsSubtitle,
                      onTap: () {
                        // Opening Diagnostics also refreshes URL-test delays
                        // and real download speeds (works in manual mode too).
                        unawaited(controller.refreshQualityNow());
                        showDialog<void>(
                          context: context,
                          builder: (_) =>
                              _DiagnosticsDialog(controller: controller, l: l),
                        );
                      },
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
                        child: Divider(
                          height: 1,
                          color: AppColors.border(dark),
                        ),
                      ),
                      _AndroidAlwaysOnCard(controller: controller),
                    ],
                    if (!android)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 10, 4),
                        child: Row(
                          children: [
                            const GradientIconTile(
                              Icons.power_settings_new_rounded,
                              size: 40,
                              radius: 12,
                            ),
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
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                          ],
                        ),
                      ),
                    if (!android)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(65, 0, 14, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.info_outline_rounded,
                                size: 13,
                                color: AppColors.faint(dark),
                              ),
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
                        child: _InlineError(
                          message: controller.autostartError!,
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
                              const GradientIconTile(
                                Icons.palette_outlined,
                                size: 40,
                                radius: 12,
                              ),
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
                              const GradientIconTile(
                                Icons.language_rounded,
                                size: 40,
                                radius: 12,
                              ),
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
                              _SegmentOption<String>(
                                value: 'ru',
                                label: l.languageRussian,
                              ),
                              _SegmentOption<String>(
                                value: 'en',
                                label: l.languageEnglish,
                              ),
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
                            child: GradientIconTile(
                              Icons.apps_rounded,
                              size: 40,
                              radius: 12,
                            ),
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
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                          ),
                        ],
                      ),
                    ),
                    if (settings.perAppEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Divider(
                          height: 1,
                          color: AppColors.border(dark),
                        ),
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
                              style: AppText.digits(
                                size: 10.5,
                                weight: FontWeight.w600,
                                color: AppColors.faint(dark),
                              ),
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
                                      ? _AndroidPerAppTile(
                                          package: item,
                                          controller: controller,
                                        )
                                      : _PerAppTile(
                                          path: item,
                                          controller: controller,
                                        ),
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
              _SectionTitle(l.settingsAdvanced),
              SectionCard(
                padding: EdgeInsets.zero,
                child: _NavRow(
                  icon: Icons.tune_rounded,
                  title: l.settingsAdvanced,
                  subtitle: l.settingsAdvancedSubtitle,
                  onTap: () => showAdvancedSettingsDialog(
                    context,
                    controller,
                  ),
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
                          if (kIsPrivateBuild) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accent(
                                  dark,
                                ).withValues(alpha: dark ? 0.18 : 0.10),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.accent(
                                    dark,
                                  ).withValues(alpha: dark ? 0.45 : 0.30),
                                ),
                              ),
                              child: Text(
                                l.privateBuildBadge,
                                style: TextStyle(
                                  fontFamily: AppText.bodyFamily,
                                  fontFamilyFallback: AppText.fallback,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: AppColors.accent(dark),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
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
                    _NavRow(
                      icon: Icons.system_update_rounded,
                      title: l.settingsUpdateCheck,
                      subtitle: _updateSubtitle(l, controller),
                      onTap: () => _checkForUpdates(context, controller),
                    ),
                    if (!android)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Divider(height: 1, color: AppColors.border(dark)),
                      ),
                    if (!android)
                      Pressable(
                        onTap: () => _openDataFolder(
                          context,
                          controller.paths.dataDir.path,
                        ),
                        borderRadius: 22,
                        hoverScale: 1.0,
                        pressScale: 0.995,
                        hoverColor: AppColors.brandBlue.withValues(
                          alpha: dark ? 0.09 : 0.04,
                        ),
                        splashColor: AppColors.brandBlue.withValues(
                          alpha: 0.10,
                        ),
                        padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const GradientIconTile(
                              Icons.folder_open_rounded,
                              size: 40,
                              radius: 12,
                            ),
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
                              child: Icon(
                                Icons.chevron_right_rounded,
                                size: 20,
                                color: AppColors.muted(dark),
                              ),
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
  static String _autoUpdateSubtitle(
    L l,
    AppController controller,
    AppSettings settings,
  ) {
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

  static String _updateSubtitle(L l, AppController controller) {
    if (controller.updateCheckRunning) return l.settingsUpdateChecking;
    final info = controller.availableUpdate;
    if (info != null) {
      if (info.isPrivateUpdate) {
        return l.settingsPrivateUpdateAvailable(info.version);
      }
      return kIsPrivateBuild
          ? l.settingsPrivateUpdateNotice(info.version)
          : l.settingsUpdateAvailable(info.version);
    }
    if ((controller.updateCheckError ?? '').trim().isNotEmpty) {
      return l.settingsUpdateError;
    }
    if (controller.settings.lastUpdateCheckAt != null) {
      return l.settingsUpdateUpToDate;
    }
    return l.settingsUpdateCheckSubtitle;
  }

  Future<void> _checkForUpdates(
    BuildContext context,
    AppController controller,
  ) async {
    final l = L.of(context);
    await controller.checkForUpdates(manual: true);
    if (!context.mounted) return;
    final info = controller.availableUpdate;
    if (info != null) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l.settingsUpdateAvailableTitle),
          content: Text(
            info.isPrivateUpdate
                ? l.settingsPrivateUpdatePrompt(info.version)
                : kIsPrivateBuild
                ? l.settingsPrivateUpdateNotice(info.version)
                : l.settingsUpdateAvailable(info.version),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l.close),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                await startUpdateDownload(info);
              },
              child: Text(
                info.isPrivateUpdate
                    ? l.settingsUpdateDownload
                    : l.settingsUpdateOpenRelease,
              ),
            ),
          ],
        ),
      );
      return;
    }
    final error = controller.updateCheckError;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error == null || error.isEmpty
                ? l.settingsUpdateUpToDate
                : error,
          ),
        ),
      );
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
                colors: [
                  Color(0xFF101E4E),
                  Color(0xFF0B1539),
                  Color(0xFF0A1230),
                ],
                stops: [0.0, 0.55, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFF6F9FF), Color(0xFFEEF4FF)],
                stops: [0.0, 0.55, 1.0],
              ),
        border: Border.all(
          color: dark ? const Color(0xFF2B4692) : const Color(0xFFDDE6FA),
        ),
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
                  color: AppColors.brandBlue.withValues(
                    alpha: dark ? 0.30 : 0.12,
                  ),
                ),
              ),
            ),
            Positioned(
              right: -70,
              bottom: -90,
              child: IgnorePointer(
                child: _PanelGlow(
                  size: 200,
                  color: AppColors.brandViolet.withValues(
                    alpha: dark ? 0.24 : 0.10,
                  ),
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
                        dark
                            ? AppColors.brandCyan.withValues(alpha: 0.70)
                            : AppColors.brandBlue.withValues(alpha: 0.45),
                        dark
                            ? AppColors.brandViolet.withValues(alpha: 0.65)
                            : AppColors.brandViolet.withValues(alpha: 0.35),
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
                  return Center(child: BrandLockup(width: lockWidth));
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
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: AppColors.muted(dark),
          ),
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
              border: Border.all(
                color: AppColors.brandBlue.withValues(
                  alpha: dark ? 0.58 : 0.42,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(
                    alpha: dark ? 0.22 : 0.12,
                  ),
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
    final letter = fileName.trim().isEmpty
        ? '•'
        : fileName.trim().characters.first.toUpperCase();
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
              border: Border.all(
                color: accent.withValues(alpha: dark ? 0.40 : 0.26),
              ),
            ),
            child: Text(
              letter,
              style: AppText.digits(
                size: 13,
                weight: FontWeight.w700,
                color: dark
                    ? Color.lerp(accent, Colors.white, 0.45)!
                    : Color.lerp(accent, Colors.black, 0.2)!,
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
            mouseCursor: busy
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            tooltip: l.removeAppTooltip,
            icon: Icon(
              Icons.close_rounded,
              size: 17,
              color: busy ? AppColors.faint(dark) : AppColors.muted(dark),
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            style: IconButton.styleFrom(
              hoverColor: AppColors.danger(dark)
                  .withValues(alpha: dark ? 0.18 : 0.10),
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

class _AndroidBatteryCardState extends State<_AndroidBatteryCard>
    with WidgetsBindingObserver {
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
    final readyColor = ready
        ? AppColors.success(dark)
        : AppColors.warning(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientIconTile(
                Icons.battery_saver_rounded,
                size: 40,
                radius: 12,
              ),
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
                            ready
                                ? Icons.check_circle_rounded
                                : Icons.warning_amber_rounded,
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
            status: notesOk
                ? l.androidNotificationsAllowed
                : l.androidNotificationsDenied,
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
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: AppColors.faint(dark),
                ),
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

class _AndroidAlwaysOnCardState extends State<_AndroidAlwaysOnCard> {
  bool _busy = false;

  Future<void> _openVpnSettings() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AndroidBridge.openVpnSettings();
    } catch (_) {
      // Some OEMs do not expose the VPN settings screen.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final warning = AppColors.warning(dark);
    final alwaysOn = widget.controller.androidAlwaysOnVpn;
    final note = alwaysOn ? l.androidAlwaysOnNoteOn : l.androidAlwaysOnNoteOff;
    final noteColor = alwaysOn ? warning : AppColors.accent(dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientIconTile(
                Icons.vpn_lock_rounded,
                size: 40,
                radius: 12,
              ),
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
              color: noteColor.withValues(alpha: dark ? 0.10 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: noteColor.withValues(alpha: dark ? 0.28 : 0.24),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 13,
                    color: noteColor,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    note,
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
          child: Icon(
            ok ? Icons.check_rounded : Icons.error_outline_rounded,
            size: 14,
            color: color,
          ),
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
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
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
      child: Icon(
        Icons.check_rounded,
        size: 16,
        color: AppColors.success(dark),
      ),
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
      if (mounted)
        setState(() => _label = AndroidApps.labelFor(widget.package));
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
    final letter = label.trim().isEmpty
        ? '•'
        : label.trim().characters.first.toUpperCase();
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
              border: Border.all(
                color: accent.withValues(alpha: dark ? 0.40 : 0.26),
              ),
            ),
            child: Text(
              letter,
              style: AppText.digits(
                size: 13,
                weight: FontWeight.w700,
                color: dark
                    ? Color.lerp(accent, Colors.white, 0.45)!
                    : Color.lerp(accent, Colors.black, 0.2)!,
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
            mouseCursor: busy
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
            tooltip: l.removeAppTooltip,
            icon: Icon(
              Icons.close_rounded,
              size: 17,
              color: busy ? AppColors.faint(dark) : AppColors.muted(dark),
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 32, height: 32),
            style: IconButton.styleFrom(
              hoverColor: AppColors.danger(dark)
                  .withValues(alpha: dark ? 0.18 : 0.10),
            ),
          ),
        ],
      ),
    );
  }
}

String _tlsAdvancedSummary(L l, AppSettings s) {
  final parts = <String>[];
  if (s.tlsFragment) {
    parts.add('Frag ${s.tlsFragmentSize} / ${s.tlsFragmentSleep}');
  }
  if (s.tlsSpoofEnabled) parts.add('Spoof ${s.tlsSpoofMethod}');
  return parts.isEmpty ? l.settingsTlsAdvancedSubtitle : parts.join(' · ');
}

Future<void> showAdvancedSettingsDialog(
  BuildContext context,
  AppController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _AdvancedSettingsDialog(controller: controller),
  );
}

class _AdvancedSettingsDialog extends StatelessWidget {
  const _AdvancedSettingsDialog({required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l = L.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final settings = controller.settings;
        final divider = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Divider(height: 1, color: AppColors.border(dark)),
        );
        final rows = <Widget>[];
        if (controller.isAndroid) {
          rows.add(
            _ResilienceSwitchRow(
              icon: Icons.signal_cellular_alt_rounded,
              title: l.settingsMobileProfile,
              subtitle: l.settingsMobileProfileSubtitle,
              value: settings.mobileProfile,
              onChanged: (value) => runUiAction(
                context,
                () => controller.setMobileProfile(value),
              ),
            ),
          );
          rows.add(divider);
        }
        rows.add(
          _ResilienceSwitchRow(
            icon: Icons.segment_rounded,
            title: l.settingsTlsFragment,
            subtitle: l.settingsTlsFragmentSubtitle,
            value: settings.tlsFragment,
            onChanged: (value) =>
                runUiAction(context, () => controller.setTlsFragment(value)),
          ),
        );
        rows.add(divider);
        rows.add(
          _NavRow(
            icon: Icons.link_rounded,
            title: l.settingsRussianTestUrl,
            subtitle: settings.normalizedTestUrl,
            onTap: () => _editTestUrl(context, controller, l),
          ),
        );
        rows.add(divider);
        rows.add(
          _NavRow(
            icon: Icons.enhanced_encryption_rounded,
            title: l.settingsTlsAdvanced,
            subtitle: _tlsAdvancedSummary(l, settings),
            onTap: () => showTlsAdvancedDialog(context, controller),
          ),
        );
        return AlertDialog(
          title: Text(l.settingsAdvanced),
          contentPadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          content: SizedBox(
            width: 430,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: rows),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.close),
            ),
          ],
        );
      },
    );
  }
}

class _ResilienceSwitchRow extends StatelessWidget {
  const _ResilienceSwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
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
          Switch(
            value: value,
            onChanged: onChanged,
            mouseCursor: SystemMouseCursors.click,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

Future<void> _editTestUrl(
  BuildContext context,
  AppController controller,
  L l,
) async {
  final value = await showDialog<String>(
    context: context,
    builder: (_) =>
        _TestUrlDialog(initial: controller.settings.normalizedTestUrl, l: l),
  );
  if (value == null || !context.mounted) return;
  await runUiAction(context, () => controller.setRussianTestUrl(value));
}

class _TestUrlDialog extends StatefulWidget {
  const _TestUrlDialog({required this.initial, required this.l});

  final String initial;
  final L l;

  @override
  State<_TestUrlDialog> createState() => _TestUrlDialogState();
}

class _TestUrlDialogState extends State<_TestUrlDialog> {
  late final TextEditingController _text;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _apply() {
    final value = _text.text.trim();
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() => _error = widget.l.settingsRussianTestUrlHelp);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.l.settingsRussianTestUrl),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.l.settingsRussianTestUrlHelp,
              style: const TextStyle(fontSize: 12, height: 1.35),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              autofocus: true,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                hintText: 'https://example.ru/check',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _apply(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.l.cancel),
        ),
        FilledButton(onPressed: _apply, child: Text(widget.l.apply)),
      ],
    );
  }
}

String _formatSpeed(int? bytesPerSecond) {
  if (bytesPerSecond == null || bytesPerSecond <= 0) return '—';
  if (bytesPerSecond >= 1000000) {
    return '${(bytesPerSecond / 1000000).toStringAsFixed(1)} МБ/с';
  }
  if (bytesPerSecond >= 1000) {
    return '${(bytesPerSecond / 1000).round()} КБ/с';
  }
  return '$bytesPerSecond Б/с';
}

String _formatClock(DateTime? time) {
  if (time == null) return '—';
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}

class _DiagnosticsDialog extends StatelessWidget {
  const _DiagnosticsDialog({required this.controller, required this.l});

  final AppController controller;
  final L l;

  Widget _row(BuildContext context, String label, String value) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted(dark),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: AppColors.text(dark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final width = MediaQuery.sizeOf(context).width > 480
        ? 430.0
        : (MediaQuery.sizeOf(context).width - 48).clamp(280.0, 430.0);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 660),
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const GradientIconTile(
                      Icons.monitor_heart_rounded,
                      size: 36,
                      radius: 10,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.diagnosticsTitle,
                        style: TextStyle(
                          fontFamily: AppText.bodyFamily,
                          fontFamilyFallback: AppText.fallback,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.text(dark),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: l.close,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    child: AnimatedBuilder(
                      animation: controller,
                      builder: (context, _) {
                        final settings = controller.settings;
                        final node = controller.displayedNode;
                        final delay = node == null
                            ? null
                            : controller.delayFor(node.internalTag);
                        final speed = node == null
                            ? null
                            : controller.downloadSpeedFor(node.internalTag);
                        final sorted = [...controller.nodes]
                          ..sort((a, b) {
                            final sa =
                                controller.downloadSpeedFor(a.internalTag) ??
                                -1;
                            final sb =
                                controller.downloadSpeedFor(b.internalTag) ??
                                -1;
                            if (sa != sb) return sb.compareTo(sa);
                            return (controller.delayFor(a.internalTag) ??
                                    999999)
                                .compareTo(
                                  controller.delayFor(b.internalTag) ?? 999999,
                                );
                          });
                        final network = switch (controller.networkType) {
                          'wifi' => l.diagnosticsWifi,
                          'cellular' => l.diagnosticsCellular,
                          'ethernet' => l.diagnosticsEthernet,
                          _ => l.diagnosticsOtherNetwork,
                        };
                        final lastSub = controller.lastSubscriptionUpdateAt;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (Platform.isAndroid)
                              _row(context, l.diagnosticsNetwork, network),
                            _row(
                              context,
                              l.diagnosticsMode,
                              controller.settings.autoSelect &&
                                      controller.autoMode
                                  ? l.diagnosticsQualityOn
                                  : l.diagnosticsManualMode,
                            ),
                            if (Platform.isAndroid)
                              _row(
                                context,
                                l.settingsMobileProfile,
                                controller.mobileProfileActive
                                    ? l.diagnosticsMobileActive
                                    : l.diagnosticsMobileInactive,
                              ),
                            _row(
                              context,
                              l.diagnosticsCurrentServer,
                              node?.name ?? l.diagnosticsNoData,
                            ),
                            _row(
                              context,
                              l.diagnosticsDelay,
                              delay == null ? '—' : '$delay мс',
                            ),
                            _row(
                              context,
                              l.diagnosticsDownloadSpeed,
                              _formatSpeed(speed),
                            ),
                            _row(
                              context,
                              l.diagnosticsTestUrl,
                              settings.normalizedTestUrl,
                            ),
                            _row(
                              context,
                              l.diagnosticsLastQuality,
                              controller.qualityProbeRunning
                                  ? l.diagnosticsChecking
                                  : _formatClock(
                                      controller.lastQualityRoundAt,
                                    ),
                            ),
                            if (lastSub != null)
                              _row(
                                context,
                                l.diagnosticsSubscription,
                                _formatClock(lastSub),
                              ),
                            if (controller.nextAutoUpdateRetryAt != null)
                              _row(
                                context,
                                l.diagnosticsRetry,
                                _formatClock(controller.nextAutoUpdateRetryAt),
                              ),
                            if (controller.autoUpdateError != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 4,
                                  bottom: 4,
                                ),
                                child: Text(
                                  controller.autoUpdateError!,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.danger(dark),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Divider(height: 1, color: AppColors.border(dark)),
                            const SizedBox(height: 8),
                            Text(
                              '${l.diagnosticsNodes} (${controller.nodes.length})',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.muted(dark),
                              ),
                            ),
                            const SizedBox(height: 4),
                            if (sorted.isEmpty)
                              Text(
                                l.diagnosticsNoData,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                            for (final item in sorted.take(6))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      controller.delayFor(item.internalTag) ==
                                              null
                                          ? '—'
                                          : '${controller.delayFor(item.internalTag)} мс',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.muted(dark),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 70,
                                      child: Text(
                                        _formatSpeed(
                                          controller.downloadSpeedFor(
                                            item.internalTag,
                                          ),
                                        ),
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.muted(dark),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 6),
                            Text(
                              l.diagnosticsSpeedSource,
                              style: TextStyle(
                                fontSize: 10,
                                height: 1.3,
                                color: AppColors.faint(dark),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SoftButton(
                  label: controller.qualityProbeRunning
                      ? l.diagnosticsChecking
                      : l.diagnosticsRefresh,
                  icon: controller.qualityProbeRunning
                      ? Icons.hourglass_top_rounded
                      : Icons.refresh_rounded,
                  onPressed: controller.status == VpnStatus.connected
                      ? () => unawaited(controller.refreshQualityNow())
                      : null,
                  expand: true,
                  height: 40,
                  fontSize: 12.5,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

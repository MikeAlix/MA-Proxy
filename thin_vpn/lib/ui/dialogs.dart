import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../android/android_apps.dart';
import '../android/android_bridge.dart';
import '../app_controller.dart';
import '../settings.dart';
import '../l10n.dart';
import '../models.dart';
import '../windows_apps.dart';
import 'common.dart';
import 'theme.dart';

// -----------------------------------------------------------------------------
// Shared sheet / dialog building blocks

class _SheetSurface extends StatelessWidget {
  const _SheetSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0C1740) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(
          color: dark ? const Color(0xFF2C4280) : const Color(0xFFE1E9F8),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.55 : 0.18),
            blurRadius: 44,
            offset: const Offset(0, -10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: child,
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        width: 38,
        height: 4.5,
        decoration: BoxDecoration(
          color: AppColors.muted(dark).withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        GradientIconTile(icon, size: 38, radius: 12),
        const SizedBox(width: 10),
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
                  fontFamily: AppText.displayFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: AppColors.text(dark),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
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
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Selectable card row shared by sheets, the DNS dialog, the domain-mode dialog
/// and the app picker.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.selected = false,
    this.subtitleMaxLines = 2,
    this.dense = false,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool selected;
  final int subtitleMaxLines;
  final bool dense;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radiusValue = dense ? 13.0 : 16.0;
    final radius = BorderRadius.circular(radiusValue);
    return Pressable(
      onTap: onTap,
      borderRadius: radiusValue,
      hoverScale: 1.0,
      pressScale: 0.985,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.10 : 0.05),
      splashColor: AppColors.brandBlue.withValues(alpha: 0.12),
      decoration: BoxDecoration(
        color: selected
            ? null
            : (dark ? const Color(0xFF101C46) : const Color(0xFFF5F8FF)),
        gradient: selected
            ? AppColors.tintGradient(dark, strength: 1.15)
            : null,
        borderRadius: radius,
        border: Border.all(
          color: selected
              ? AppColors.brandBlue.withValues(alpha: dark ? 0.60 : 0.45)
              : (dark ? const Color(0xFF243A72) : const Color(0xFFE1E9F8)),
        ),
      ),
      padding: dense
          ? const EdgeInsets.fromLTRB(9, 6, 9, 6)
          : const EdgeInsets.fromLTRB(11, 10, 11, 10),
      child: Row(
        children: [
          GradientIconTile(
            icon,
            size: dense ? 34 : 40,
            radius: dense ? 10 : 12,
            filled: selected,
          ),
          SizedBox(width: dense ? 9 : 11),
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
                    fontSize: dense ? 13 : 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.05,
                    color: AppColors.text(dark),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: subtitleMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 11.5,
                      height: 1.34,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted(dark),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[SizedBox(width: dense ? 6 : 8), trailing!],
        ],
      ),
    );
  }
}

class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected, this.size = 20});

  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: selected ? AppColors.brandGradientDiagonal : null,
        color: selected ? null : AppColors.soft(dark),
        border: Border.all(
          color: selected
              ? Colors.white.withValues(alpha: 0.35)
              : AppColors.borderStrong(dark),
          width: selected ? 1.2 : 1.5,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppColors.brandBlue.withValues(alpha: 0.48),
                  blurRadius: 10,
                  spreadRadius: -1,
                ),
              ]
            : null,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 160),
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: selected
            ? Icon(
                Icons.check_rounded,
                key: const ValueKey<bool>(true),
                size: size * 0.62,
                color: Colors.white,
              )
            : const SizedBox.shrink(key: ValueKey<bool>(false)),
      ),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Icon(
      Icons.chevron_right_rounded,
      size: 20,
      color: AppColors.muted(dark),
    );
  }
}

/// Accepts only absolute http/https links with a host.
bool _isHttpUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

class _DialogCancelButton extends StatelessWidget {
  const _DialogCancelButton();

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => Navigator.of(context).pop(),
      style: TextButton.styleFrom(enabledMouseCursor: SystemMouseCursors.click),
      child: Text(L.of(context).cancel),
    );
  }
}

// -----------------------------------------------------------------------------
// Import sheet

Future<void> showImportSheet(
  BuildContext context,
  AppController controller,
) async {
  final hostContext = context;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheetContext) {
      final l = L.of(sheetContext);

      void closeAnd(Future<void> Function() action) {
        Navigator.of(sheetContext).pop();
        Future<void>.delayed(const Duration(milliseconds: 160), () async {
          if (!hostContext.mounted) return;
          await action();
        });
      }

      return _SheetSurface(
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _SheetHeader(
                    icon: Icons.add_link_rounded,
                    title: l.importTitle,
                  ),
                ),
                const SizedBox(height: 12),
                _ChoiceRow(
                  icon: Icons.content_paste_rounded,
                  title: l.importClipboard,
                  subtitle: l.importClipboardSubtitle,
                  trailing: const _Chevron(),
                  onTap: () => closeAnd(() async {
                    await runUiAction(
                      hostContext,
                      controller.importFromClipboard,
                    );
                  }),
                ),
                const SizedBox(height: 8),
                _ChoiceRow(
                  icon: Icons.link_rounded,
                  title: l.importLink,
                  subtitle: l.importLinkSubtitle,
                  trailing: const _Chevron(),
                  onTap: () => closeAnd(() async {
                    final url = await promptText(
                      hostContext,
                      title: l.importLinkDialogTitle,
                      hint: l.importLinkHint,
                      confirmLabel: l.add,
                      keyboardType: TextInputType.url,
                      validator: (value) =>
                          _isHttpUrl(value) ? null : l.errorInvalidUrl,
                    );
                    if (url == null || !hostContext.mounted) return;
                    await runUiAction(
                      hostContext,
                      () => controller.importFromUrl(url),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                _ChoiceRow(
                  icon: Icons.folder_open_rounded,
                  title: l.importFile,
                  subtitle: l.importFileSubtitle,
                  trailing: const _Chevron(),
                  onTap: () => closeAnd(() async {
                    final file = await openFile(
                      acceptedTypeGroups: [
                        XTypeGroup(
                          label: l.importFileTypeLabel,
                          // Android's document picker maps extensions to MIME types;
                          // .conf/.ovpn often have none, so show every file there.
                          extensions: Platform.isAndroid
                              ? null
                              : const [
                                  'txt',
                                  'json',
                                  'yaml',
                                  'yml',
                                  'conf',
                                  'ovpn',
                                ],
                          mimeTypes: Platform.isAndroid ? const ['*/*'] : null,
                        ),
                      ],
                    );
                    if (file == null || !hostContext.mounted) return;
                    await runUiAction(
                      hostContext,
                      () => controller.importFromFile(
                        file.path,
                        name: p.basenameWithoutExtension(file.path),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

// -----------------------------------------------------------------------------
// Subscriptions sheet

Future<void> showProfilesSheet(
  BuildContext context,
  AppController controller,
) async {
  final hostContext = context;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (sheetContext) {
      return AnimatedBuilder(
        animation: controller,
        builder: (sheetContext, _) {
          final l = L.of(sheetContext);
          final profiles = controller.store.profiles;
          return _SheetSurface(
            child: SafeArea(
              top: false,
              child: SizedBox(
                height: MediaQuery.sizeOf(sheetContext).height * 0.78,
                child: Column(
                  children: [
                    const _SheetHandle(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                      child: _SheetHeader(
                        icon: Icons.layers_rounded,
                        title: l.subscriptions,
                        subtitle: l.subscriptionsCount(profiles.length),
                        trailing: IconActionButton(
                          icon: Icons.add_rounded,
                          tooltip: l.addSubscriptionTooltip,
                          filled: true,
                          onPressed: () =>
                              showImportSheet(hostContext, controller),
                        ),
                      ),
                    ),
                    if (profiles.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
                        child: _AutoUpdateStrip(
                          minutes: controller.settings.autoUpdateMinutes,
                        ),
                      ),
                    Expanded(
                      child: profiles.isEmpty
                          ? _ProfilesEmpty(
                              onAdd: () =>
                                  showImportSheet(hostContext, controller),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              itemCount: profiles.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) => _ProfileTile(
                                controller: controller,
                                profile: profiles[index],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Subtle one-line auto-update status under the subscriptions header.
class _AutoUpdateStrip extends StatelessWidget {
  const _AutoUpdateStrip({required this.minutes});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final on = minutes > 0;
    return Tooltip(
      message: l.autoUpdateNote,
      child: Row(
        children: [
          Icon(
            on ? Icons.sync_rounded : Icons.sync_disabled_rounded,
            size: 13,
            color: on ? AppColors.accent(dark) : AppColors.faint(dark),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              l.autoUpdateHint(minutes),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: on ? AppColors.muted(dark) : AppColors.faint(dark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilesEmpty extends StatelessWidget {
  const _ProfilesEmpty({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.tintGradient(dark),
                border: Border.all(
                  color: AppColors.brandBlue.withValues(
                    alpha: dark ? 0.35 : 0.22,
                  ),
                ),
              ),
              child: const Center(child: BrandIcon(size: 56)),
            ),
            const SizedBox(height: 16),
            Text(
              l.subscriptionsEmpty,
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
            const SizedBox(height: 18),
            GradientButton(
              label: l.addSubscription,
              icon: Icons.add_rounded,
              onPressed: onAdd,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.controller, required this.profile});

  final AppController controller;
  final VpnProfile profile;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final busy = controller.isBusy;
    final hasUrl = profile.url != null && profile.url!.trim().isNotEmpty;
    final kindLabel = switch (profile.kind) {
      ProfileKind.url => l.kindUrl,
      ProfileKind.file => l.kindFile,
      ProfileKind.clipboard => l.kindClipboard,
    };
    final meta = <String>[
      kindLabel,
      l.serversCount(profile.nodes.length),
      if (profile.updatedAt != null) _formatDate(profile.updatedAt!),
    ].join(' · ');
    final danger = AppColors.danger(dark);

    return SectionCard(
      padding: const EdgeInsets.fromLTRB(12, 11, 8, 8),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GradientIconTile(_kindIcon(profile.kind), size: 40, radius: 12),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.bodyFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.05,
                        color: AppColors.text(dark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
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
              const SizedBox(width: 6),
              Switch(
                value: profile.active,
                onChanged: busy
                    ? null
                    : (_) => runUiAction(
                        context,
                        () => controller.toggleProfileActive(profile),
                      ),
                mouseCursor: busy
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.click,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ],
          ),
          if (profile.lastError != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(9, 7, 9, 7),
              decoration: BoxDecoration(
                color: danger.withValues(alpha: dark ? 0.10 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: danger.withValues(alpha: 0.25)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.error_outline_rounded,
                      size: 14,
                      color: danger,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      profile.lastError!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: AppText.bodyFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 11,
                        height: 1.32,
                        fontWeight: FontWeight.w500,
                        color: dark
                            ? const Color(0xFFFFC9D1)
                            : const Color(0xFF8A2333),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 7),
          Wrap(
            spacing: 2,
            runSpacing: 2,
            children: [
              if (hasUrl)
                _MiniAction(
                  icon: Icons.refresh_rounded,
                  label: l.refresh,
                  onTap: busy
                      ? null
                      : () => runUiAction(
                          context,
                          () => controller.updateProfile(profile),
                        ),
                ),
              if (!hasUrl)
                _MiniAction(
                  icon: Icons.link_rounded,
                  label: l.profileSetUrl,
                  onTap: busy
                      ? null
                      : () async {
                          final url = await promptText(
                            context,
                            title: l.profileSetUrlDialogTitle,
                            hint: l.importLinkHint,
                            confirmLabel: l.save,
                            keyboardType: TextInputType.url,
                            validator: (value) =>
                                _isHttpUrl(value) ? null : l.errorInvalidUrl,
                          );
                          if (url == null || !context.mounted) return;
                          await runUiAction(
                            context,
                            () => controller.setProfileUrl(profile, url.trim()),
                          );
                        },
                ),
              _MiniAction(
                icon: Icons.edit_rounded,
                label: l.rename,
                onTap: busy
                    ? null
                    : () async {
                        final name = await promptText(
                          context,
                          title: l.renameDialogTitle,
                          initial: profile.name,
                          confirmLabel: l.save,
                        );
                        if (name == null || !context.mounted) return;
                        await runUiAction(
                          context,
                          () => controller.renameProfile(profile, name),
                        );
                      },
              ),
              _MiniAction(
                icon: Icons.delete_outline_rounded,
                label: l.delete,
                color: danger,
                onTap: busy
                    ? null
                    : () async {
                        final confirmed = await showConfirmDialog(
                          context,
                          title: l.deleteConfirmTitle,
                          message: l.deleteConfirmMessage(profile.name),
                          confirmLabel: l.delete,
                        );
                        if (!confirmed || !context.mounted) return;
                        await runUiAction(
                          context,
                          () => controller.deleteProfile(profile),
                        );
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }

  static IconData _kindIcon(ProfileKind kind) => switch (kind) {
    ProfileKind.url => Icons.link_rounded,
    ProfileKind.file => Icons.insert_drive_file_outlined,
    ProfileKind.clipboard => Icons.content_paste_rounded,
  };

  static String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)} ${two(date.hour)}:${two(date.minute)}';
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;
    final foreground = enabled
        ? (color ?? AppColors.accent(dark))
        : AppColors.faint(dark);
    return Pressable(
      onTap: onTap,
      borderRadius: 9,
      hoverScale: 1.0,
      pressScale: 0.95,
      hoverColor: foreground.withValues(alpha: dark ? 0.14 : 0.08),
      splashColor: foreground.withValues(alpha: 0.16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.05,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Text prompt

Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
  String? hint,
  TextInputType? keyboardType,
  String? Function(String value)? validator,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PromptDialog(
      title: title,
      confirmLabel: confirmLabel,
      initial: initial,
      hint: hint,
      keyboardType: keyboardType,
      validator: validator,
    ),
  );
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.confirmLabel,
    required this.initial,
    this.hint,
    this.keyboardType,
    this.validator,
  });

  final String title;
  final String confirmLabel;
  final String initial;
  final String? hint;
  final TextInputType? keyboardType;
  final String? Function(String value)? validator;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text;
    final error = widget.validator?.call(value);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 380,
        child: TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: widget.keyboardType,
          style: TextStyle(
            fontFamily: AppText.bodyFamily,
            fontFamilyFallback: AppText.fallback,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.text(dark),
          ),
          cursorColor: AppColors.accent(dark),
          decoration: InputDecoration(hintText: widget.hint, errorText: _error),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// DNS preset dialog

Future<void> showDnsDialog(
  BuildContext context,
  AppController controller,
) async {
  final result = await showDialog<({String preset, String custom})>(
    context: context,
    builder: (_) => _DnsDialog(
      initialPreset: controller.settings.dnsPreset,
      initialCustom: controller.settings.customDns,
    ),
  );
  if (result == null || !context.mounted) return;
  if (result.preset == 'custom') {
    await runUiAction(context, () => controller.setCustomDns(result.custom));
  } else {
    await runUiAction(context, () => controller.setDnsPreset(result.preset));
  }
}

class _DnsDialog extends StatefulWidget {
  const _DnsDialog({required this.initialPreset, required this.initialCustom});

  final String initialPreset;
  final String initialCustom;

  @override
  State<_DnsDialog> createState() => _DnsDialogState();
}

class _DnsDialogState extends State<_DnsDialog> {
  late String _preset;
  late final TextEditingController _custom;

  @override
  void initState() {
    super.initState();
    _preset = kDnsPresets.any((item) => item.id == widget.initialPreset)
        ? widget.initialPreset
        : kDnsPresets.first.id;
    _custom = TextEditingController(text: widget.initialCustom);
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  bool get _canApply => _preset != 'custom' || _custom.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final customValue = _custom.text.trim();
    return AlertDialog(
      title: Text(l.settingsDnsLabel),
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in kDnsPresets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    children: [
                      _ChoiceRow(
                        icon: item.id == 'custom'
                            ? Icons.tune_rounded
                            : Icons.dns_rounded,
                        title: item.id == 'custom'
                            ? l.dnsPresetCustom
                            : item.label,
                        subtitle: item.id == 'custom'
                            ? (customValue.isEmpty
                                  ? l.settingsDnsCustomNotSet
                                  : customValue)
                            : item.address,
                        selected: _preset == item.id,
                        onTap: () => setState(() => _preset = item.id),
                        trailing: _RadioMark(selected: _preset == item.id),
                      ),
                      if (item.id == 'custom' && _preset == 'custom')
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
                          child: TextField(
                            controller: _custom,
                            autofocus: true,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.text(dark),
                            ),
                            cursorColor: AppColors.accent(dark),
                            decoration: InputDecoration(
                              hintText: l.settingsCustomDnsHint,
                              prefixIcon: const Icon(
                                Icons.link_rounded,
                                size: 18,
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) {
                              if (_canApply) {
                                Navigator.of(context).pop((
                                  preset: _preset,
                                  custom: _custom.text.trim(),
                                ));
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: _canApply
              ? () =>
                    Navigator.of(context)
                        .pop((preset: _preset, custom: _custom.text.trim()))
              : null,
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
            disabledMouseCursor: SystemMouseCursors.basic,
          ),
          child: Text(l.apply),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Russian domains mode dialog

Future<void> showDomainModeDialog(
  BuildContext context,
  AppController controller,
) async {
  final current = controller.settings.domainMode == 'allProxy'
      ? 'allProxy'
      : 'ruDirect';
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _DomainModeDialog(initialMode: current),
  );
  if (result == null || !context.mounted) return;
  await runUiAction(context, () => controller.setDomainMode(result));
}

class _DomainModeDialog extends StatefulWidget {
  const _DomainModeDialog({required this.initialMode});

  final String initialMode;

  @override
  State<_DomainModeDialog> createState() => _DomainModeDialogState();
}

class _DomainModeDialogState extends State<_DomainModeDialog> {
  late String _mode;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode == 'allProxy' ? 'allProxy' : 'ruDirect';
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return AlertDialog(
      title: Text(l.settingsDomainDialogTitle),
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ChoiceRow(
                icon: Icons.call_split_rounded,
                title: l.domainRuDirectTitle,
                subtitle: l.domainRuDirectSubtitle,
                subtitleMaxLines: 5,
                selected: _mode == 'ruDirect',
                onTap: () => setState(() => _mode = 'ruDirect'),
                trailing: _RadioMark(selected: _mode == 'ruDirect'),
              ),
              const SizedBox(height: 8),
              _ChoiceRow(
                icon: Icons.public_rounded,
                title: l.domainAllProxyTitle,
                subtitle: l.domainAllProxySubtitle,
                subtitleMaxLines: 5,
                selected: _mode == 'allProxy',
                onTap: () => setState(() => _mode = 'allProxy'),
                trailing: _RadioMark(selected: _mode == 'allProxy'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_mode),
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
          ),
          child: Text(l.apply),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Subscription auto-update interval dialog

Future<void> showAutoUpdateDialog(
  BuildContext context,
  AppController controller,
) async {
  final result = await showDialog<int>(
    context: context,
    builder: (_) => _AutoUpdateDialog(
      initialMinutes: controller.settings.autoUpdateMinutes,
      controller: controller,
    ),
  );
  if (result == null || !context.mounted) return;
  await runUiAction(context, () => controller.setAutoUpdateMinutes(result));
}

class _AutoUpdateDialog extends StatefulWidget {
  const _AutoUpdateDialog({
    required this.initialMinutes,
    required this.controller,
  });

  final int initialMinutes;
  final AppController controller;

  @override
  State<_AutoUpdateDialog> createState() => _AutoUpdateDialogState();
}

class _AutoUpdateDialogState extends State<_AutoUpdateDialog> {
  late int _minutes;
  bool _checking = false;
  String? _checkError;

  @override
  void initState() {
    super.initState();
    _minutes = AppSettings.autoUpdateChoices.contains(widget.initialMinutes)
        ? widget.initialMinutes
        : 60;
  }

  Future<void> _checkNow() async {
    if (_checking || widget.controller.autoUpdateRunning) return;
    setState(() {
      _checking = true;
      _checkError = null;
    });
    try {
      await widget.controller.checkSubscriptionsNow();
    } catch (error) {
      if (mounted) setState(() => _checkError = '$error');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      title: Text(l.settingsAutoUpdate),
      titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      contentPadding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      actionsPadding: const EdgeInsets.fromLTRB(14, 2, 14, 12),
      content: SizedBox(
        width: 400,
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) {
            final controller = widget.controller;
            final hasUrlSubs = controller.hasUrlSubscriptions;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _statusCard(l, dark, controller, hasUrlSubs),
                  const SizedBox(height: 10),
                  for (final minutes in AppSettings.autoUpdateChoices)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: _ChoiceRow(
                        icon: minutes == 0
                            ? Icons.timer_off_outlined
                            : Icons.schedule_rounded,
                        title: l.autoUpdateInterval(minutes),
                        selected: _minutes == minutes,
                        dense: true,
                        onTap: () => setState(() => _minutes = minutes),
                        trailing: _RadioMark(
                          selected: _minutes == minutes,
                          size: 20,
                        ),
                      ),
                    ),
                  if (hasUrlSubs)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.info_outline_rounded,
                              size: 14,
                              color: AppColors.faint(dark),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l.autoUpdateNote,
                              style: TextStyle(
                                fontFamily: AppText.bodyFamily,
                                fontFamilyFallback: AppText.fallback,
                                fontSize: 11,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                                color: AppColors.faint(dark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_minutes),
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
          ),
          child: Text(l.apply),
        ),
      ],
    );
  }

  /// Live auto-update status card: last subscription update, last check,
  /// current error (if any) and the manual «Проверить сейчас» action.  Without
  /// URL subscriptions it shows only the explanatory note.
  Widget _statusCard(
    L l,
    bool dark,
    AppController controller,
    bool hasUrlSubs,
  ) {
    final running = controller.autoUpdateRunning || _checking;
    final error = running
        ? null
        : (controller.autoUpdateError ?? _checkError)?.trim();
    final updatedAt = controller.lastSubscriptionUpdateAt;
    final checkedAt = controller.lastAutoUpdateCheckAt;
    final danger = AppColors.danger(dark);
    final errorTextColor = dark
        ? const Color(0xFFFFC9D1)
        : const Color(0xFF8A2333);
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101C46) : const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: dark ? const Color(0xFF243A72) : const Color(0xFFE1E9F8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hasUrlSubs)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppColors.accent(dark),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.autoUpdateNote,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 11.5,
                      height: 1.38,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted(dark),
                    ),
                  ),
                ),
              ],
            )
          else ...[
            Row(
              children: [
                Icon(
                  Icons.sync_rounded,
                  size: 14,
                  color: AppColors.accent(dark),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.settingsAutoUpdate,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text(dark),
                    ),
                  ),
                ),
                if (running) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      strokeCap: StrokeCap.round,
                      color: AppColors.accent(dark),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            _AutoUpdateStatusLine(
              label: l.autoUpdateLastUpdateLabel,
              value: updatedAt != null
                  ? formatClock(updatedAt)
                  : l.autoUpdateNever,
              muted: updatedAt == null,
            ),
            const SizedBox(height: 5),
            _AutoUpdateStatusLine(
              label: l.autoUpdateLastCheckLabel,
              value: running
                  ? l.autoUpdateRunningLabel
                  : (checkedAt != null
                        ? formatClock(checkedAt)
                        : l.autoUpdateNotCheckedYet),
              muted: !running && checkedAt == null,
              accent: running,
            ),
            if (error != null && error.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                decoration: BoxDecoration(
                  color: danger.withValues(alpha: dark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: danger.withValues(alpha: 0.28)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.error_outline_rounded,
                        size: 14,
                        color: danger,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l.autoUpdateErrorLabel,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: errorTextColor,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            error,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 11,
                              height: 1.34,
                              fontWeight: FontWeight.w500,
                              color: errorTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 9),
            _AutoUpdateCheckButton(
              running: running,
              label: running ? l.autoUpdateRunningLabel : l.autoUpdateCheckNow,
              onTap: running ? null : _checkNow,
            ),
            if (_minutes <= 0) ...[
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 12,
                      color: AppColors.faint(dark),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      l.autoUpdateManualOnlyNote,
                      style: TextStyle(
                        fontFamily: AppText.bodyFamily,
                        fontFamilyFallback: AppText.fallback,
                        fontSize: 10.5,
                        height: 1.32,
                        fontWeight: FontWeight.w500,
                        color: AppColors.faint(dark),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// One "label … value" line inside the auto-update status card.
class _AutoUpdateStatusLine extends StatelessWidget {
  const _AutoUpdateStatusLine({
    required this.label,
    required this.value,
    this.muted = false,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool muted;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final valueColor = accent
        ? AppColors.accent(dark)
        : (muted ? AppColors.faint(dark) : AppColors.text(dark));
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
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
        ),
        const SizedBox(width: 8),
        // Not Flexible: the label takes the remaining width and must not be
        // squeezed by a flex share that the short HH:mm value never uses.
        Text(
          value,
          maxLines: 1,
          style: accent
              ? TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                )
              : AppText.digits(
                  size: 12,
                  weight: FontWeight.w700,
                  color: valueColor,
                ),
        ),
      ],
    );
  }
}

/// Brand-tinted 34 px action used for «Проверить сейчас» in the auto-update
/// dialog.  Shows a spinner and stays disabled while a check is running.
class _AutoUpdateCheckButton extends StatelessWidget {
  const _AutoUpdateCheckButton({
    required this.label,
    required this.onTap,
    this.running = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool running;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;
    final fg = enabled ? AppColors.accent(dark) : AppColors.faint(dark);
    return Pressable(
      onTap: onTap,
      borderRadius: 10,
      hoverScale: 1.02,
      pressScale: 0.97,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.14 : 0.07),
      splashColor: AppColors.brandBlue.withValues(alpha: 0.14),
      decoration: BoxDecoration(
        color: enabled
            ? AppColors.brandBlue.withValues(alpha: dark ? 0.22 : 0.11)
            : (dark ? const Color(0xFF16234F) : const Color(0xFFEDF1FA)),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: enabled
              ? AppColors.brandBlue.withValues(alpha: dark ? 0.46 : 0.32)
              : AppColors.border(dark),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: SizedBox(
        height: 32,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (running)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    strokeCap: StrokeCap.round,
                    color: fg,
                  ),
                )
              else
                Icon(Icons.refresh_rounded, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.0,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Android background setup sheet

/// Opens the universal Android background-reliability setup sheet: battery
/// optimization, notifications, app settings and the OEM background-activity /
/// auto-start manager (Xiaomi/MIUI, Samsung One UI, realme/OPPO/OnePlus,
/// others), with a per-vendor guide.  The OEM auto-start permission is only
/// for background survival — the app never registers boot autostart.  Status
/// is live: every action refreshes it through
/// [AppController.refreshAndroidPermissions] and the sheet also refreshes when
/// the app resumes from a system screen.
Future<void> showAndroidBackgroundSetupDialog(
  BuildContext context,
  AppController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _AndroidBackgroundSetupSheet(controller: controller),
  );
}

class _AndroidBackgroundSetupSheet extends StatefulWidget {
  const _AndroidBackgroundSetupSheet({required this.controller});

  final AppController controller;

  @override
  State<_AndroidBackgroundSetupSheet> createState() =>
      _AndroidBackgroundSetupSheetState();
}

class _AndroidBackgroundSetupSheetState
    extends State<_AndroidBackgroundSetupSheet>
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
      // Permissions refresh is best-effort; the next resume retries.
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
    final opened = await AndroidBridge.requestIgnoreBatteryOptimizations();
    if (!opened) await AndroidBridge.openBatteryOptimizationSettings();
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
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    return _SheetSurface(
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, _) {
              final batteryOk = widget.controller.androidBatteryExempt;
              final notesOk = widget.controller.androidNotificationsEnabled;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _SheetHandle(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                    child: Row(
                      children: [
                        const GradientIconTile(
                          Icons.battery_saver_rounded,
                          size: 38,
                          radius: 12,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l.batteryTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppText.displayFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                              color: AppColors.text(dark),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          mouseCursor: SystemMouseCursors.click,
                          tooltip: l.close,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: AppColors.muted(dark),
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 36,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l.androidBgSetupIntro,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 12,
                              height: 1.42,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted(dark),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _BgSetupRow(
                            icon: Icons.battery_saver_rounded,
                            title: l.androidBatteryOptimization,
                            statusOk: batteryOk,
                            statusText: batteryOk
                                ? l.androidAllowed
                                : l.androidNotAllowed,
                            trailing: batteryOk
                                ? const _BgStatusCheck()
                                : _BgActionChip(
                                    label: l.androidAllow,
                                    tinted: true,
                                    onTap: _busy ? null : _allowBattery,
                                  ),
                          ),
                          const SizedBox(height: 8),
                          _BgSetupRow(
                            icon: Icons.notifications_active_rounded,
                            title: l.androidNotifications,
                            statusOk: notesOk,
                            statusText: notesOk
                                ? l.androidNotificationsAllowed
                                : l.androidNotificationsDenied,
                            trailing: notesOk
                                ? const _BgStatusCheck()
                                : _BgActionChip(
                                    label: l.androidAllow,
                                    tinted: true,
                                    onTap: _busy ? null : _allowNotifications,
                                  ),
                          ),
                          const SizedBox(height: 8),
                          _BgSetupRow(
                            icon: Icons.settings_applications_rounded,
                            title: l.androidAppSettings,
                            hint: l.androidAppSettingsHint,
                            trailing: _BgActionChip(
                              label: l.androidOpen,
                              onTap: _busy ? null : _openAppSettings,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _BgSetupRow(
                            icon: Icons.restart_alt_rounded,
                            title: l.androidAutoStart,
                            hint: l.androidAutoStartHint,
                            trailing: _BgActionChip(
                              label: l.androidOpen,
                              onTap: _busy ? null : _openAutoStart,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.fromLTRB(10, 9, 10, 7),
                            decoration: BoxDecoration(
                              color: AppColors.brandBlue.withValues(
                                alpha: dark ? 0.12 : 0.07,
                              ),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: AppColors.brandBlue.withValues(
                                  alpha: dark ? 0.30 : 0.20,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline_rounded,
                                      size: 14,
                                      color: AppColors.accent(dark),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        l.androidGuideTitle,
                                        style: TextStyle(
                                          fontFamily: AppText.bodyFamily,
                                          fontFamilyFallback: AppText.fallback,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.text(dark),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                _BgGuideLine(
                                  text: l.androidGuideXiaomi,
                                  dark: dark,
                                ),
                                _BgGuideLine(
                                  text: l.androidGuideSamsung,
                                  dark: dark,
                                ),
                                _BgGuideLine(
                                  text: l.androidGuideRealme,
                                  dark: dark,
                                ),
                                _BgGuideLine(
                                  text: l.androidGuideOther,
                                  dark: dark,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    child: SoftButton(
                      label: l.androidDone,
                      onPressed: () => Navigator.of(context).pop(),
                      expand: true,
                      height: 42,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One permission/instruction row inside the Android background setup sheet.
class _BgSetupRow extends StatelessWidget {
  const _BgSetupRow({
    required this.icon,
    required this.title,
    this.hint,
    this.statusText,
    this.statusOk,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final String? statusText;
  final bool? statusOk;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ok = statusOk;
    final statusColor = ok == null
        ? AppColors.muted(dark)
        : (ok ? AppColors.success(dark) : AppColors.danger(dark));
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF101C46) : const Color(0xFFF5F8FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: dark ? const Color(0xFF243A72) : const Color(0xFFE1E9F8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GradientIconTile(icon, size: 34, radius: 10, filled: ok == true),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.05,
                    color: AppColors.text(dark),
                  ),
                ),
                if (statusText != null) ...[
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        ok == true
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 12,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          statusText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppText.bodyFamily,
                            fontFamilyFallback: AppText.fallback,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    hint!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 10.5,
                      height: 1.32,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted(dark),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 7), trailing!],
        ],
      ),
    );
  }
}

/// Quiet 30 px action chip used in the Android setup rows («Разрешить» /
/// «Открыть»).  [tinted] is the brand-tinted variant for the primary allow
/// actions; the neutral variant matches the sheet's rows.
/// One vendor line of the universal Android background guide
/// (Xiaomi/MIUI, Samsung One UI, realme/OPPO/OnePlus, other Android).
class _BgGuideLine extends StatelessWidget {
  const _BgGuideLine({required this.text, required this.dark});

  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.brandBlue.withValues(alpha: dark ? 0.85 : 0.7),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 11,
                height: 1.38,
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

class _BgActionChip extends StatelessWidget {
  const _BgActionChip({
    required this.label,
    required this.onTap,
    this.tinted = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;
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
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: SizedBox(
        height: 28,
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.0,
              color: enabled ? AppColors.accent(dark) : AppColors.faint(dark),
            ),
          ),
        ),
      ),
    );
  }
}

class _BgStatusCheck extends StatelessWidget {
  const _BgStatusCheck();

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

// -----------------------------------------------------------------------------
// Application picker

Future<List<String>?> showAppPicker(BuildContext context) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => const _AppPickerDialog(),
  );
}

class _AppPickerDialog extends StatefulWidget {
  const _AppPickerDialog();

  @override
  State<_AppPickerDialog> createState() => _AppPickerDialogState();
}

class _AppPickerDialogState extends State<_AppPickerDialog> {
  final TextEditingController _search = TextEditingController();
  final Set<String> _selected = <String>{};
  List<AppChoice> _apps = <AppChoice>[];
  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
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

  Future<void> _load() async {
    if (Platform.isAndroid) {
      // Android: package names of installed launcher apps (QUERY_ALL_PACKAGES),
      // applied natively by MaVpnService's VpnService.Builder allowlist.
      try {
        final apps = await AndroidApps.load(refresh: true);
        if (!mounted) return;
        setState(() {
          _apps = [
            for (final app in apps)
              AppChoice(name: app.label, path: app.package),
          ];
          _loading = false;
          _loadFailed = _apps.isEmpty;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _apps = <AppChoice>[];
          _loading = false;
          _loadFailed = true;
        });
      }
      return;
    }
    final results = await Future.wait([
      WindowsApps.listInstalled(),
      WindowsApps.listRunning(),
    ]);
    if (!mounted) return;
    final merged = <String, AppChoice>{};
    for (final list in results) {
      for (final app in list) {
        merged.putIfAbsent(app.path.toLowerCase(), () => app);
      }
    }
    final apps = merged.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    setState(() {
      _apps = apps;
      _loading = false;
      _loadFailed = apps.isEmpty;
    });
  }

  List<AppChoice> get _visible {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _apps;
    return _apps
        .where(
          (app) =>
              app.name.toLowerCase().contains(query) ||
              app.path.toLowerCase().contains(query),
        )
        .toList();
  }

  Future<void> _pickManual() async {
    final l = L.of(context);
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: l.programsLabel, extensions: const ['exe']),
      ],
    );
    if (file == null || !mounted) return;
    final choice = AppChoice(
      name: p.basenameWithoutExtension(file.path),
      path: file.path,
    );
    setState(() {
      final key = file.path.toLowerCase();
      if (!_apps.any((app) => app.path.toLowerCase() == key)) {
        _apps = [
          ..._apps,
          choice,
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      }
      _selected.add(file.path);
      _loadFailed = false;
      _loading = false;
      _search.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = MediaQuery.sizeOf(context);
    final visible = _visible;
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
      contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      actionsPadding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      title: Row(
        children: [
          const GradientIconTile(Icons.apps_rounded, size: 38, radius: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l.appPickerTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.displayFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: 21,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                color: AppColors.text(dark),
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: math.min(420, size.width - 80),
        height: math.min(420, math.max(220, size.height - 300)),
        child: Column(
          children: [
            TextField(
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
                hintText: Platform.isAndroid
                    ? l.appPickerSearchHintAndroid
                    : l.appPickerSearchHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 40,
                  minHeight: 40,
                ),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _search.clear,
                        mouseCursor: SystemMouseCursors.click,
                        tooltip: l.clearSearch,
                        icon: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: AppColors.muted(dark),
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 34,
                          height: 34,
                        ),
                      ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 38,
                  minHeight: 38,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Text(
                  l.selectedCount(_selected.length),
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted(dark),
                  ),
                ),
                const Spacer(),
                if (!_loading && _apps.isNotEmpty)
                  Text(
                    '${visible.length} / ${_apps.length}',
                    style: AppText.digits(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: AppColors.faint(dark),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _loading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.8,
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l.loading,
                            style: TextStyle(
                              fontFamily: AppText.bodyFamily,
                              fontFamilyFallback: AppText.fallback,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.muted(dark),
                            ),
                          ),
                        ],
                      ),
                    )
                  : visible.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_rounded,
                              size: 32,
                              color: AppColors.faint(dark),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _loadFailed
                                  ? (Platform.isAndroid
                                        ? l.appPickerLoadErrorAndroid
                                        : l.appPickerLoadError)
                                  : l.appPickerEmpty,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: AppText.bodyFamily,
                                fontFamilyFallback: AppText.fallback,
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted(dark),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 4),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 2),
                      itemBuilder: (context, index) {
                        final app = visible[index];
                        final selected = _selected.contains(app.path);
                        return Pressable(
                          onTap: () {
                            setState(() {
                              if (!_selected.add(app.path)) {
                                _selected.remove(app.path);
                              }
                            });
                          },
                          borderRadius: 12,
                          hoverScale: 1.0,
                          pressScale: 0.99,
                          hoverColor: AppColors.brandBlue.withValues(
                            alpha: dark ? 0.10 : 0.05,
                          ),
                          splashColor: AppColors.brandBlue.withValues(
                            alpha: 0.12,
                          ),
                          decoration: BoxDecoration(
                            gradient: selected
                                ? AppColors.tintGradient(dark, strength: 1.1)
                                : null,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppColors.brandBlue.withValues(
                                      alpha: dark ? 0.55 : 0.42,
                                    )
                                  : Colors.transparent,
                            ),
                          ),
                          padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                          child: Row(
                            children: [
                              _AppAvatar(name: app.name, selected: selected),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      app.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: AppText.bodyFamily,
                                        fontFamilyFallback: AppText.fallback,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.text(dark),
                                      ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      app.path,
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
                              const SizedBox(width: 8),
                              _RadioMark(selected: selected, size: 20),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 6),
            if (!Platform.isAndroid)
              SoftButton(
                label: l.appPickerManual,
                icon: Icons.folder_open_rounded,
                onPressed: _pickManual,
                expand: true,
                height: 38,
                fontSize: 12.5,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
          ],
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.of(context).pop(_selected.toList()),
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
            disabledMouseCursor: SystemMouseCursors.basic,
          ),
          child: Text(
            _selected.isEmpty ? l.add : l.appPickerAddCount(_selected.length),
          ),
        ),
      ],
    );
  }
}

class _AppAvatar extends StatelessWidget {
  const _AppAvatar({required this.name, required this.selected});

  final String name;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.appAccent(name);
    final letter = name.trim().isEmpty
        ? '•'
        : name.trim().characters.first.toUpperCase();
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        gradient: selected ? AppColors.brandGradientDiagonal : null,
        color: selected ? null : accent.withValues(alpha: dark ? 0.20 : 0.14),
        borderRadius: BorderRadius.circular(10),
        border: selected
            ? null
            : Border.all(color: accent.withValues(alpha: dark ? 0.38 : 0.26)),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: AppText.digits(
          size: 14,
          weight: FontWeight.w700,
          color: selected
              ? Colors.white
              : (dark
                    ? Color.lerp(accent, Colors.white, 0.45)!
                    : Color.lerp(accent, Colors.black, 0.2)!),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// WARP chain dialog

Future<void> showWarpChainDialog(
  BuildContext context,
  AppController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _WarpChainDialog(controller: controller),
  );
}

class _WarpChainDialog extends StatefulWidget {
  const _WarpChainDialog({required this.controller});

  final AppController controller;

  @override
  State<_WarpChainDialog> createState() => _WarpChainDialogState();
}

class _WarpChainDialogState extends State<_WarpChainDialog> {
  late String _role;
  late String _mode;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _role = widget.controller.settings.warpChainRole;
    _mode = widget.controller.settings.warpMode;
  }

  Future<void> _apply() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.controller.setWarpChain(role: _role, mode: _mode);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return AlertDialog(
      title: Text(l.warpDialogTitle),
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.warpHint,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: AppColors.muted(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _ChoiceRow(
                icon: Icons.shield_outlined,
                title: l.warpRoleUnblocker,
                subtitle: l.warpRoleUnblockerSubtitle,
                subtitleMaxLines: 4,
                selected: _role == 'unblocker',
                onTap: () => setState(() => _role = 'unblocker'),
                trailing: _RadioMark(selected: _role == 'unblocker'),
              ),
              const SizedBox(height: 8),
              _ChoiceRow(
                icon: Icons.visibility_off_outlined,
                title: l.warpRoleExtraSecurity,
                subtitle: l.warpRoleExtraSecuritySubtitle,
                subtitleMaxLines: 4,
                selected: _role == 'extra_security',
                onTap: () => setState(() => _role = 'extra_security'),
                trailing: _RadioMark(selected: _role == 'extra_security'),
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l.settingsWarpMode,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: AppColors.muted(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              _ChoiceRow(
                icon: Icons.auto_awesome_rounded,
                title: l.warpModeAuto,
                subtitle: l.warpModeAutoSubtitle,
                subtitleMaxLines: 2,
                dense: true,
                selected: _mode == 'warp_auto',
                onTap: () => setState(() => _mode = 'warp_auto'),
                trailing: _RadioMark(selected: _mode == 'warp_auto'),
              ),
              const SizedBox(height: 6),
              _ChoiceRow(
                icon: Icons.lock_outline_rounded,
                title: l.warpModeWireguard,
                subtitle: l.warpModeWireguardSubtitle,
                subtitleMaxLines: 2,
                dense: true,
                selected: _mode == 'warp',
                onTap: () => setState(() => _mode = 'warp'),
                trailing: _RadioMark(selected: _mode == 'warp'),
              ),
              const SizedBox(height: 6),
              _ChoiceRow(
                icon: Icons.blur_on_rounded,
                title: l.warpModeAwg,
                subtitle: l.warpModeAwgSubtitle,
                subtitleMaxLines: 2,
                dense: true,
                selected: _mode == 'warp_awg',
                onTap: () => setState(() => _mode = 'warp_awg'),
                trailing: _RadioMark(selected: _mode == 'warp_awg'),
              ),
              const SizedBox(height: 6),
              _ChoiceRow(
                icon: Icons.http_rounded,
                title: l.warpModeMasque,
                subtitle: l.warpModeMasqueSubtitle,
                subtitleMaxLines: 2,
                dense: true,
                selected: _mode == 'warp_masque',
                onTap: () => setState(() => _mode = 'warp_masque'),
                trailing: _RadioMark(selected: _mode == 'warp_masque'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: _saving ? null : _apply,
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
          ),
          child: Text(l.apply),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Advanced TLS parameters dialog

Future<void> showTlsAdvancedDialog(
  BuildContext context,
  AppController controller,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _TlsAdvancedDialog(controller: controller),
  );
}

class _TlsAdvancedDialog extends StatefulWidget {
  const _TlsAdvancedDialog({required this.controller});

  final AppController controller;

  @override
  State<_TlsAdvancedDialog> createState() => _TlsAdvancedDialogState();
}

class _TlsAdvancedDialogState extends State<_TlsAdvancedDialog> {
  late final TextEditingController _fragmentSize;
  late final TextEditingController _fragmentSleep;
  late final TextEditingController _paddingSize;
  late final TextEditingController _spoofSni;
  late final TextEditingController _spoofTtl;
  late bool _mixedSniCase;
  late bool _padding;
  late bool _spoof;
  late String _method;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _fragmentSize = TextEditingController(text: s.tlsFragmentSize);
    _fragmentSleep = TextEditingController(text: s.tlsFragmentSleep);
    _paddingSize = TextEditingController(text: s.tlsPaddingSize);
    _spoofSni = TextEditingController(text: s.tlsSpoofSni);
    _spoofTtl = TextEditingController(text: '${s.tlsSpoofTtl}');
    _mixedSniCase = s.tlsMixedSniCase;
    _padding = s.tlsPadding;
    _spoof = s.tlsSpoofEnabled;
    _method = s.tlsSpoofMethod;
  }

  @override
  void dispose() {
    _fragmentSize.dispose();
    _fragmentSleep.dispose();
    _paddingSize.dispose();
    _spoofSni.dispose();
    _spoofTtl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final l = L.of(context);
    final size = normalizeRange(_fragmentSize.text, '', max: 60000);
    final sleep = normalizeRange(_fragmentSleep.text, '', max: 60000);
    if (size.isEmpty || sleep.isEmpty) {
      setState(() => _error = l.tlsAdvancedInvalidRange);
      return;
    }
    final padding = _padding
        ? normalizeRange(_paddingSize.text, '', max: 16000)
        : normalizeRange(_paddingSize.text, '1200-1500', max: 16000);
    if (padding.isEmpty) {
      setState(() => _error = l.tlsAdvancedInvalidPadding);
      return;
    }
    final ttl = int.tryParse(_spoofTtl.text.trim());
    if (_spoof && (ttl == null || ttl < 1 || ttl > 255)) {
      setState(() => _error = l.tlsAdvancedInvalidTtl);
      return;
    }
    final sni = _spoofSni.text.trim();
    if (_spoof && sni.isEmpty) {
      setState(() => _error = l.tlsAdvancedInvalidSni);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.controller.setTlsAdvanced(
        fragmentSize: size,
        fragmentSleep: sleep,
        mixedSniCase: _mixedSniCase,
        padding: _padding,
        paddingSize: padding,
        spoof: _spoof,
        spoofSni: sni.isEmpty ? 'www.google.com' : sni,
        spoofMethod: _method,
        spoofTtl: ttl ?? 8,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return AlertDialog(
      title: Text(l.tlsAdvancedDialogTitle),
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.tlsAdvancedHint,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: AppColors.muted(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _fragmentSize,
                      decoration: InputDecoration(
                        labelText: l.tlsFragmentSize,
                        hintText: l.tlsFragmentRangeHint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _fragmentSleep,
                      decoration: InputDecoration(
                        labelText: l.tlsFragmentSleep,
                        hintText: l.tlsFragmentRangeHint,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(
                  l.tlsMixedSniCase,
                  style: const TextStyle(fontSize: 13),
                ),
                value: _mixedSniCase,
                onChanged: (v) => setState(() => _mixedSniCase = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(l.tlsPadding, style: const TextStyle(fontSize: 13)),
                value: _padding,
                onChanged: (v) => setState(() => _padding = v),
              ),
              TextField(
                controller: _paddingSize,
                enabled: _padding,
                decoration: InputDecoration(
                  labelText: l.tlsPaddingSize,
                  hintText: l.tlsFragmentRangeHint,
                ),
              ),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(l.tlsSpoof, style: const TextStyle(fontSize: 13)),
                value: _spoof,
                onChanged: (v) => setState(() => _spoof = v),
              ),
              TextField(
                controller: _spoofSni,
                enabled: _spoof,
                decoration: InputDecoration(labelText: l.tlsSpoofSni),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: AppSettings.spoofMethods.contains(_method)
                    ? _method
                    : 'wrong-sequence',
                decoration: InputDecoration(labelText: l.tlsSpoofMethod),
                items: [
                  for (final method in AppSettings.spoofMethods)
                    DropdownMenuItem(value: method, child: Text(method)),
                ],
                onChanged: _spoof
                    ? (value) {
                        if (value != null) setState(() => _method = value);
                      }
                    : null,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _spoofTtl,
                enabled: _spoof && _method == 'fake-ttl',
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.tlsSpoofTtl),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        _DialogCancelButton(),
        FilledButton(
          onPressed: _saving ? null : _save,
          style: FilledButton.styleFrom(
            enabledMouseCursor: SystemMouseCursors.click,
          ),
          child: Text(l.apply),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// DNS tunnels dialog

Future<void> showDnsTunnelsDialog(
  BuildContext context,
  AppController controller,
) async {
  final nodes = controller.dnsTunnelNodes;
  if (nodes.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (context) {
        final l = L.of(context);
        return AlertDialog(
          title: Text(l.dnsTunnelsDialogTitle),
          content: Text('${l.dnsTunnelsDialogBody}\n\n${l.dnsTunnelsNoNodes}'),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l.apply),
            ),
          ],
        );
      },
    );
    return;
  }
  final selected = await showDialog<VpnNode>(
    context: context,
    builder: (_) => _DnsTunnelsDialog(nodes: nodes),
  );
  if (selected == null || !context.mounted) return;
  await runUiAction(context, () => controller.selectNode(selected));
}

class _DnsTunnelsDialog extends StatelessWidget {
  const _DnsTunnelsDialog({required this.nodes});

  final List<VpnNode> nodes;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    return AlertDialog(
      title: Text(l.dnsTunnelsDialogTitle),
      contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.dnsTunnelsDialogBody,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  color: AppColors.muted(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final node in nodes) ...[
                _ChoiceRow(
                  icon: Icons.dns_outlined,
                  title: node.name,
                  subtitle: '${node.protocol} · ${node.sourceName}',
                  subtitleMaxLines: 2,
                  dense: true,
                  onTap: () => Navigator.of(context).pop(node),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ),
      actions: [_DialogCancelButton()],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'android_bridge.dart';

/// First-launch battery-optimization prompt for Android.
///
/// Android may stop background apps to save battery; a foreground VPN service plus a
/// battery-optimization exemption keeps the tunnel alive with the screen off and in
/// other apps. The prompt is shown once (the fact is remembered natively, so it does
/// not come back on every launch), and it never blocks the UI:
///  - "Disable optimization" opens the system dialog
///    `ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` for MA Proxy; if the user declines
///    there, a follow-up explains how to enable it in Settings (and opens the battery
///    optimization list);
///  - "Open settings" goes straight to `ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS`;
///  - "Not now" closes it.
///
/// Called from the Android entrypoint after the first frame (see `main.dart`).
Future<void> maybeShowBatteryOptimizationPrompt(
  BuildContext context, {
  required String language,
}) async {
  final english = language == 'en';
  try {
    if (await AndroidBridge.isIgnoringBatteryOptimizations()) {
      if (!await AndroidBridge.getBatteryPromptShown()) {
        await AndroidBridge.setBatteryPromptShown(true);
      }
      return;
    }
    if (await AndroidBridge.getBatteryPromptShown()) return;
    if (!context.mounted) return;
    await AndroidBridge.setBatteryPromptShown(true);
    final navigator = Navigator.of(context, rootNavigator: true);
    final choice = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FirstBatteryPromptDialog(english: english),
    );
    if (choice == 'settings') {
      await AndroidBridge.openBatteryOptimizationSettings();
      return;
    }
    if (choice != 'request') return;
    final launched = await AndroidBridge.requestIgnoreBatteryOptimizations();
    if (!launched) return;
    // When the user comes back from the system dialog, check whether the exemption
    // took effect; if not, point them to the battery optimization settings list.
    final observer = _BatteryResumeObserver(() async {
      if (await AndroidBridge.isIgnoringBatteryOptimizations()) return;
      if (!navigator.mounted) return;
      // NavigatorState.context has no Navigator ancestor; its Overlay's does.
      final dialogContext = navigator.overlay?.context;
      if (dialogContext == null) return;
      final again = await showDialog<String>(
        context: dialogContext,
        barrierDismissible: true,
        builder: (_) => _BatteryStillOptimizedDialog(english: english),
      );
      if (again == 'settings') {
        await AndroidBridge.openBatteryOptimizationSettings();
      }
    });
    WidgetsBinding.instance.addObserver(observer);
  } catch (_) {
    // A prompt must never break startup.
  }
}

class _BatteryResumeObserver with WidgetsBindingObserver {
  _BatteryResumeObserver(this.onResumed);

  final Future<void> Function() onResumed;
  bool _armed = true;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _armed) {
      _armed = false;
      WidgetsBinding.instance.removeObserver(this);
      onResumed();
    }
  }
}

class _BatteryIconBadge extends StatelessWidget {
  const _BatteryIconBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 22, color: scheme.primary),
    );
  }
}

class _FirstBatteryPromptDialog extends StatelessWidget {
  const _FirstBatteryPromptDialog({required this.english});

  final bool english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = english ? 'Background VPN operation' : 'Фоновая работа VPN';
    final body = english
        ? 'Android may stop MA Proxy in the background to save battery, and the VPN would disconnect.\n\n'
            'Allow MA Proxy to run without battery optimization so the connection stays on with the screen off and while you use other apps.'
        : 'Android может остановить MA Proxy в фоне для экономии заряда, и VPN отключится.\n\n'
            'Разрешите MA Proxy работать без оптимизации батареи, чтобы соединение не прерывалось при выключенном экране и в других приложениях.';
    final hint = english
        ? 'Android will show a system confirmation dialog.'
        : 'Android покажет системное окно подтверждения.';
    final primary = english ? 'Disable optimization' : 'Отключить оптимизацию';
    final settings = english ? 'Open settings' : 'Открыть настройки';
    final later = english ? 'Not now' : 'Не сейчас';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const _BatteryIconBadge(icon: Icons.battery_saver_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.42,
                  color: scheme.onSurface.withValues(alpha: 0.92),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop('request'),
                  icon: const Icon(Icons.battery_charging_full_rounded, size: 18),
                  label: Text(primary),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop('settings'),
                      child: Text(settings),
                    ),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop('later'),
                      child: Text(later),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatteryStillOptimizedDialog extends StatelessWidget {
  const _BatteryStillOptimizedDialog({required this.english});

  final bool english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = english
        ? 'Battery optimization is still on'
        : 'Оптимизация батареи всё ещё включена';
    final body = english
        ? 'The VPN may disconnect in the background. Open the battery optimization settings and choose “Unrestricted” (or “Don’t optimize”) for MA Proxy.'
        : 'VPN может отключаться в фоне. Откройте настройки оптимизации батареи и выберите «Без ограничений» (или «Не оптимизировать») для MA Proxy.';
    final open = english ? 'Open settings' : 'Открыть настройки';
    final close = english ? 'Close' : 'Закрыть';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const _BatteryIconBadge(icon: Icons.battery_alert_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  height: 1.42,
                  color: scheme.onSurface.withValues(alpha: 0.92),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop('settings'),
                  child: Text(open),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop('close'),
                  child: Text(close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../core_engine.dart';
import '../l10n.dart';
import 'theme.dart';

// -----------------------------------------------------------------------------
// Formatting

/// Human-readable byte size, localized through [L] («12,3 МБ» / «12.3 MB»).
String formatBytes(int bytes, [L? l10n]) {
  final l = l10n ?? const L(AppLanguage.ru);
  if (bytes < 0) return '—';
  if (bytes < 1024) return '$bytes ${l.unitBytes}';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} ${l.unitKb}';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ${l.unitMb}';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} ${l.unitGb}';
}

/// Human-readable transfer speed: «2.4 МБ/с» / «2.4 MB/s».
String formatSpeed(int bytesPerSecond, [L? l10n]) {
  final l = l10n ?? const L(AppLanguage.ru);
  if (bytesPerSecond <= 0) return '0 ${l.unitBytes}/${l.unitPerSecond}';
  return '${formatBytes(bytesPerSecond, l)}/${l.unitPerSecond}';
}

/// Local 24-hour `HH:mm`, used for auto-update status lines.
String formatClock(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}';
}

// -----------------------------------------------------------------------------
// Cursor-safe pressable surface

/// A tappable surface that always shows the hand cursor on hover, scales
/// gently on hover/press and draws its background with [Ink] so splashes stay
/// visible above gradients.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.decoration,
    this.padding,
    this.borderRadius = 14,
    this.hoverScale = 1.0,
    this.pressScale = 1.0,
    this.hoverColor,
    this.splashColor,
    this.semanticLabel,
    this.enabledCursor = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BoxDecoration? decoration;
  final EdgeInsetsGeometry? padding;
  final double borderRadius;
  final double hoverScale;
  final double pressScale;
  final Color? hoverColor;
  final Color? splashColor;
  final String? semanticLabel;

  /// Set to false for row-like surfaces that should keep the basic arrow even
  /// when covered by a larger tappable parent.
  final bool enabledCursor;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _pressed = false;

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
    final enabled = widget.onTap != null;
    final cursor = enabled && widget.enabledCursor
        ? SystemMouseCursors.click
        : SystemMouseCursors.basic;
    final scale = !enabled
        ? 1.0
        : _pressed
            ? widget.pressScale
            : _hovered
                ? widget.hoverScale
                : 1.0;
    final radius = BorderRadius.circular(widget.borderRadius);
    final surface = Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: widget.decoration,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          mouseCursor: cursor,
          borderRadius: radius,
          hoverColor: widget.hoverColor,
          splashColor: widget.splashColor,
          highlightColor: Colors.transparent,
          child: widget.padding == null
              ? widget.child
              : Padding(padding: widget.padding!, child: widget.child),
        ),
      ),
    );
    Widget result = MouseRegion(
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
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: surface,
        ),
      ),
    );
    if (widget.semanticLabel != null) {
      result = Semantics(
        button: true,
        label: widget.semanticLabel,
        excludeSemantics: true,
        child: result,
      );
    }
    return result;
  }
}

// -----------------------------------------------------------------------------
// Buttons

/// Primary gradient pill.  The brand gradient is veiled with deep navy so the
/// white label keeps a comfortable contrast while the button still reads as
/// blue → cyan → violet.
class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 42,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.fontSize = 13,
    this.iconSize = 18,
    this.iconGap = 6,
    this.radius = 14,
    this.expand = false,
    this.trailing,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double iconSize;
  final double iconGap;
  final double radius;
  final bool expand;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null;
    final radiusValue = BorderRadius.circular(radius);
    final compact = height <= 36;
    final labelText = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: AppText.bodyFamily,
        fontFamilyFallback: AppText.fallback,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: enabled ? Colors.white : AppColors.faint(dark),
        shadows: enabled
            ? const [Shadow(color: Color(0x55001030), blurRadius: 8, offset: Offset(0, 1))]
            : null,
      ),
    );
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: iconSize, color: enabled ? Colors.white : AppColors.faint(dark)),
          SizedBox(width: iconGap),
        ],
        if (expand) Flexible(child: labelText) else labelText,
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );
    return SizedBox(
      height: height,
      width: expand ? double.infinity : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radiusValue,
          boxShadow: enabled
              ? (compact
                  ? [
                      BoxShadow(
                        color: AppColors.brandBlue.withValues(alpha: dark ? 0.40 : 0.32),
                        blurRadius: 14,
                        spreadRadius: -2,
                        offset: const Offset(0, 5),
                      ),
                      BoxShadow(
                        color: AppColors.brandViolet.withValues(alpha: dark ? 0.22 : 0.16),
                        blurRadius: 16,
                        spreadRadius: -4,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: AppColors.brandBlue.withValues(alpha: dark ? 0.42 : 0.34),
                        blurRadius: 18,
                        spreadRadius: -2,
                        offset: const Offset(0, 7),
                      ),
                      BoxShadow(
                        color: AppColors.brandViolet.withValues(alpha: dark ? 0.24 : 0.18),
                        blurRadius: 22,
                        spreadRadius: -4,
                        offset: const Offset(0, 9),
                      ),
                    ])
              : null,
        ),
        child: Pressable(
          onTap: onPressed,
          borderRadius: radius,
          hoverScale: 1.02,
          pressScale: 0.97,
          decoration: BoxDecoration(
            borderRadius: radiusValue,
            gradient: enabled ? AppColors.brandGradientDiagonal : null,
            color: enabled ? null : (dark ? const Color(0xFF1E2C58) : const Color(0xFFC8D4EC)),
          ),
          hoverColor: Colors.white.withValues(alpha: 0.10),
          splashColor: Colors.white.withValues(alpha: 0.18),
          padding: EdgeInsets.zero,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (enabled)
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: radiusValue,
                        color: const Color(0x66071235),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: padding,
                child: content,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Secondary tonal pill (light surface, brand border, accent icon).
class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.badge,
    this.height = 42,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.fontSize = 13,
    this.iconSize = 18,
    this.iconGap = 6,
    this.radius = 14,
    this.expand = false,
    this.trailing,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final String? badge;
  final double height;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double iconSize;
  final double iconGap;
  final double radius;
  final bool expand;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null;
    final foreground = enabled ? AppColors.text(dark) : AppColors.faint(dark);
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: iconSize, color: enabled ? AppColors.accent(dark) : AppColors.faint(dark)),
          SizedBox(width: iconGap),
        ],
        if (expand)
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.bodyFamily,
                fontFamilyFallback: AppText.fallback,
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.1,
                color: foreground,
              ),
            ),
          )
        else
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppText.bodyFamily,
              fontFamilyFallback: AppText.fallback,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              color: foreground,
            ),
          ),
        if (badge != null) ...[
          const SizedBox(width: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
            decoration: BoxDecoration(
              color: AppColors.brandBlue.withValues(alpha: dark ? 0.26 : 0.12),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              badge!,
              style: AppText.digits(size: 9.5, weight: FontWeight.w700, color: AppColors.accent(dark), height: 1.15),
            ),
          ),
        ],
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );
    return SizedBox(
      height: height,
      width: expand ? double.infinity : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: height <= 36
              ? [
                  BoxShadow(
                    color: dark ? Colors.black.withValues(alpha: 0.22) : AppColors.brandBlue.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [
                  BoxShadow(
                    color: dark ? Colors.black.withValues(alpha: 0.26) : AppColors.brandBlue.withValues(alpha: 0.09),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Pressable(
          onTap: onPressed,
          borderRadius: radius,
          hoverScale: 1.02,
          pressScale: 0.97,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF111D48) : Colors.white,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: enabled ? AppColors.borderStrong(dark) : AppColors.border(dark)),
          ),
          hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.12 : 0.05),
          splashColor: AppColors.brandBlue.withValues(alpha: 0.14),
          padding: padding,
          child: Center(widthFactor: 1, heightFactor: 1, child: content),
        ),
      ),
    );
  }
}

/// Compact 40×40 icon button used in page headers and sheets.  `filled` gives
/// the brand gradient circle-like tile; otherwise a soft tonal surface.
class IconActionButton extends StatelessWidget {
  const IconActionButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.size = 40,
    this.radius = 13,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null;
    final brightness = filled && enabled;
    return Tooltip(
      message: tooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: brightness
              ? [
                  BoxShadow(
                    color: AppColors.brandBlue.withValues(alpha: dark ? 0.42 : 0.34),
                    blurRadius: 16,
                    spreadRadius: -2,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Pressable(
          onTap: onPressed,
          borderRadius: radius,
          hoverScale: 1.06,
          pressScale: 0.94,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: brightness ? AppColors.brandGradientDiagonal : null,
            color: brightness
                ? null
                : (dark ? const Color(0xFF111D48) : Colors.white),
            border: brightness ? null : Border.all(color: AppColors.borderStrong(dark)),
          ),
          hoverColor: brightness ? Colors.white.withValues(alpha: 0.12) : AppColors.brandBlue.withValues(alpha: dark ? 0.12 : 0.06),
          splashColor: brightness ? Colors.white.withValues(alpha: 0.2) : AppColors.brandBlue.withValues(alpha: 0.14),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: Icon(
                icon,
                size: size * 0.5,
                color: brightness
                    ? Colors.white
                    : (enabled ? AppColors.accent(dark) : AppColors.faint(dark)),
                shadows: brightness
                    ? const [Shadow(color: Color(0x66001A4D), blurRadius: 8, offset: Offset(0, 2))]
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Light/dark toggle shown in the Home header (and in the wide rail).
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key, required this.controller, this.size = 42});

  final AppController controller;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final l = L.of(context);
    final next = dark ? 'light' : 'dark';
    final icon = dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded;
    return Tooltip(
      message: l.themeToggleTooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.28) : AppColors.brandBlue.withValues(alpha: 0.10),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Pressable(
          onTap: () => runUiAction(context, () => controller.setThemeMode(next)),
          borderRadius: 14,
          hoverScale: 1.06,
          pressScale: 0.94,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF111D48) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.borderStrong(dark)),
          ),
          hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.14 : 0.06),
          splashColor: AppColors.brandBlue.withValues(alpha: 0.16),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 240),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => RotationTransition(
                  turns: Tween<double>(begin: 0.72, end: 1.0).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: Icon(
                  icon,
                  key: ValueKey<bool>(dark),
                  size: size * 0.46,
                  color: dark ? const Color(0xFFFFD98A) : AppColors.accent(dark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Brand marks

class BrandIcon extends StatelessWidget {
  const BrandIcon({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/branding/icon-256.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
    );
  }
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.height = 52});

  final double height;

  /// Natural aspect ratio of the current wordmark PNG (1823 × 411).
  static const double aspectRatio = 1823 / 411;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: height * aspectRatio,
      child: Image.asset(
        dark ? 'assets/branding/wordmark-new-dark.png' : 'assets/branding/wordmark-new-light.png',
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        cacheWidth: 1823,
        filterQuality: FilterQuality.high,
        excludeFromSemantics: true,
      ),
    );
  }
}

/// The «MA Proxy» wordmark with «MAX ANONIM PROXY» justified to exactly the
/// same visible width, as in the brand lockup.
///
/// The wordmark PNG (1823 × 411) is cropped to its ink, so the lockup's box
/// starts at the M and ends at the y; the motto is tracked so its first
/// glyph's pen starts at the left edge and its last glyph's pen ends at the
/// right edge.
///
/// Use [height] for a wordmark of a given box height (Home header) or [width]
/// to fit an exact visible width (About panel).
class BrandLockup extends StatelessWidget {
  const BrandLockup({
    super.key,
    this.height,
    this.width,
    this.mottoSize = 9.0,
    this.mottoGap = 4.5,
  }) : assert(height != null || width != null);

  final double? height;
  final double? width;
  final double mottoSize;
  final double mottoGap;

  static const double nativeWidth = 1823;
  static const double nativeHeight = 411;
  static const double inkLeft = 0;
  static const double inkRight = 1823;
  static const double inkWidth = inkRight - inkLeft;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final l = L.of(context);
    final targetWidth = width ?? (height ?? 52) * (inkWidth / nativeHeight);
    final boxHeight = targetWidth * (nativeHeight / inkWidth);
    final fullWidth = targetWidth * (nativeWidth / inkWidth);
    final mottoColor = dark ? const Color(0xFFA9B8DC) : const Color(0xFF6B7894);
    return SizedBox(
      width: targetWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: boxHeight,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.center,
                minWidth: fullWidth,
                maxWidth: fullWidth,
                child: Image.asset(
                  dark ? 'assets/branding/wordmark-new-dark.png' : 'assets/branding/wordmark-new-light.png',
                  width: fullWidth,
                  height: boxHeight,
                  fit: BoxFit.contain,
                  cacheWidth: nativeWidth.round(),
                  filterQuality: FilterQuality.high,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          SizedBox(height: mottoGap),
          _JustifiedMotto(
            text: l.brandMotto,
            width: targetWidth,
            fontSize: mottoSize,
            color: mottoColor,
          ),
        ],
      ),
    );
  }
}

/// Tracks «MAX ANONIM PROXY» so the pen advance of the last glyph ends at
/// [width].  Flutter adds `letterSpacing` after every glyph (including the
/// last), so the visible pen span grows by `(glyphs - 1) * spacing`; we solve
/// for that and let the invisible trailing spacing overflow to the right.
class _JustifiedMotto extends StatelessWidget {
  const _JustifiedMotto({
    required this.text,
    required this.width,
    required this.fontSize,
    required this.color,
  });

  final String text;
  final double width;
  final double fontSize;
  final Color color;

  static double _measure(String text, double fontSize, double letterSpacing) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: AppText.displayFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: letterSpacing,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final measured = painter.width;
    painter.dispose();
    return measured;
  }

  @override
  Widget build(BuildContext context) {
    final glyphs = text.characters.length;
    final natural = _measure(text, fontSize, 0);
    final spacing = glyphs > 1 ? (width - natural) / (glyphs - 1) : 0.0;
    final lineWidth = natural + spacing * glyphs;
    return SizedBox(
      width: width,
      height: fontSize * 1.2,
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 0,
        maxWidth: double.infinity,
        // The engine centres the tracked glyph run inside the line box (the
        // box is one trailing letter-spacing wider than the glyph run), so
        // the run's ink starts ~spacing/2 right of the box.  Shift it back by
        // half a step so the first and last glyphs hit the lockup edges.
        child: Transform.translate(
          offset: Offset(-spacing / 2, 0),
          child: MediaQuery.withNoTextScaling(
            child: SizedBox(
              width: lineWidth,
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: TextStyle(
                  fontFamily: AppText.displayFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: spacing,
                  height: 1.0,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «MAX ANONIM PROXY» — the letter-spaced brand expansion from the lockup.
class BrandMotto extends StatelessWidget {
  const BrandMotto({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Text(
      L.of(context).brandMotto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppText.motto.copyWith(color: dark ? const Color(0xFF93A4CC) : const Color(0xFF6B7894)),
    );
  }
}

// -----------------------------------------------------------------------------
// Page scaffolding

class CenteredPage extends StatelessWidget {
  const CenteredPage({
    super.key,
    required this.child,
    this.maxWidth = 720,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.icon,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          GradientIconTile(icon!, size: 42, radius: 13),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  color: AppColors.text(dark),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12.5,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                    color: AppColors.muted(dark),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(width: 10),
          Row(mainAxisSize: MainAxisSize.min, children: actions),
        ],
      ],
    );
  }
}

/// Rounded card used across all pages.  Tappable cards get the hand cursor,
/// hover tint and ripple through [Pressable].
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.gradient,
    this.radius = 22,
    this.borderColor,
    this.shadow = true,
    this.hoverScale = 1.0,
    this.pressScale = 1.0,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;
  final double radius;
  final Color? borderColor;
  final bool shadow;
  final double hoverScale;
  final double pressScale;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shape = BorderRadius.circular(radius);
    final hasFill = color != null || gradient != null;
    final decoration = BoxDecoration(
      color: gradient != null ? null : (color ?? AppColors.card(dark)),
      gradient: gradient,
      borderRadius: shape,
      border: Border.all(
        color: borderColor ?? (hasFill ? AppColors.brandBorder(dark).withValues(alpha: 0.7) : AppColors.border(dark)),
      ),
    );
    final shadows = shadow
        ? [
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.30) : AppColors.brandBlue.withValues(alpha: 0.07),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: dark ? Colors.black.withValues(alpha: 0.16) : AppColors.brandBlue.withValues(alpha: 0.05),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ]
        : null;
    if (onTap == null) {
      return DecoratedBox(
        decoration: decoration.copyWith(boxShadow: shadows),
        child: Padding(padding: padding, child: child),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, boxShadow: shadows),
      child: Pressable(
        onTap: onTap,
        borderRadius: radius,
        hoverScale: hoverScale,
        pressScale: pressScale,
        decoration: decoration,
        padding: padding,
        hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.09 : 0.04),
        splashColor: AppColors.brandBlue.withValues(alpha: 0.10),
        child: child,
      ),
    );
  }
}

/// 40 px rounded icon tile with the soft brand tint.  `filled` switches to the
/// full brand gradient with a white icon for primary actions.
class GradientIconTile extends StatelessWidget {
  const GradientIconTile(
    this.icon, {
    super.key,
    this.size = 42,
    this.radius = 14,
    this.filled = false,
    this.color,
  });

  final IconData icon;
  final double size;
  final double radius;
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (filled) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: AppColors.brandGradientDiagonal,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: AppColors.brandBlue.withValues(alpha: dark ? 0.42 : 0.32),
              blurRadius: 16,
              spreadRadius: -2,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(
          icon,
          size: size * 0.48,
          color: Colors.white,
          shadows: const [Shadow(color: Color(0x66001A4D), blurRadius: 8, offset: Offset(0, 2))],
        ),
      );
    }
    final accent = color ?? AppColors.accent(dark);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.tintGradient(dark),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: accent.withValues(alpha: dark ? 0.34 : 0.22)),
      ),
      child: Icon(icon, size: size * 0.48, color: accent),
    );
  }
}

// -----------------------------------------------------------------------------
// Small brand components

/// Protocol pill with a stable colour family per protocol (VLESS blue, VMess
/// cyan, Trojan violet, Shadowsocks green, Hysteria amber, …).
class ProtocolBadge extends StatelessWidget {
  const ProtocolBadge(this.label, {super.key, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = AppColors.protocolColor(label);
    final foreground = dark
        ? Color.lerp(base, Colors.white, 0.46)!
        : Color.lerp(base, Colors.black, 0.24)!;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3.5 : 4.5,
      ),
      decoration: BoxDecoration(
        color: base.withValues(alpha: dark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: base.withValues(alpha: dark ? 0.36 : 0.22)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          fontFamily: AppText.displayFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: compact ? 9.5 : 10,
          fontWeight: FontWeight.w700,
          height: 1.1,
          letterSpacing: 0.4,
          color: foreground,
        ),
      ),
    );
  }
}

class StatusDot extends StatelessWidget {
  const StatusDot(this.color, {super.key, this.size = 10});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.5),
            blurRadius: size * 1.4,
            spreadRadius: size * 0.15,
          ),
        ],
      ),
    );
  }
}

/// Glowing status dot with a gentle breathing pulse when [active].
class PulsingDot extends StatefulWidget {
  const PulsingDot({
    super.key,
    required this.color,
    this.size = 8,
    this.active = true,
  });

  final Color color;
  final double size;
  final bool active;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    if (widget.active) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulsingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        final alpha = widget.active ? 0.55 + 0.45 * t : 0.9;
        final size = widget.size;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: alpha),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: widget.active ? 0.35 + 0.35 * t : 0.45),
                blurRadius: size * (1.4 + 0.8 * t),
                spreadRadius: size * 0.15,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Latency pill: green < 150 ms, amber < 400 ms, red otherwise.
class DelayBadge extends StatelessWidget {
  const DelayBadge(this.delay, {super.key, this.compact = true});

  final int? delay;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final value = delay;
    final Color color;
    final String text;
    if (value == null) {
      color = AppColors.faint(dark);
      text = '—';
    } else {
      text = L.of(context).delayMs(value);
      color = value < 150
          ? AppColors.success(dark)
          : value < 400
              ? AppColors.warning(dark)
              : AppColors.danger(dark);
    }
    final foreground = value == null
        ? color
        : dark
            ? Color.lerp(color, Colors.white, 0.18)!
            : Color.lerp(color, Colors.black, 0.12)!;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3.5 : 4.5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: AppText.digits(
          size: compact ? 10.5 : 11.5,
          weight: FontWeight.w700,
          color: foreground,
          height: 1.1,
        ),
      ),
    );
  }
}

/// Backwards-compatible alias kept for any older call site.
class DelayLabel extends StatelessWidget {
  const DelayLabel(this.delay, {super.key});

  final int? delay;

  @override
  Widget build(BuildContext context) => DelayBadge(delay);
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({super.key, required this.message, this.onDismiss});

  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = AppColors.danger(dark);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: dark ? color.withValues(alpha: 0.12) : const Color(0xFFFFEEF0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: dark ? 0.34 : 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(Icons.error_outline_rounded, color: color, size: 18),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Text(
                message,
                style: TextStyle(
                  fontFamily: AppText.bodyFamily,
                  fontFamilyFallback: AppText.fallback,
                  fontSize: 12.5,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: dark ? const Color(0xFFFFC9D1) : const Color(0xFF8A2333),
                ),
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              onPressed: onDismiss,
              mouseCursor: SystemMouseCursors.click,
              tooltip: L.of(context).dismiss,
              icon: Icon(Icons.close_rounded, size: 17, color: color),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 30, height: 30),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

/// Tinted informational/warning notice (no-available-proxies, autostart, …).
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.color,
  });

  final IconData icon;
  final String message;
  final String? title;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = color ?? AppColors.warning(dark);
    final fg = dark ? Color.lerp(tint, Colors.white, 0.22)! : Color.lerp(tint, Colors.black, 0.12)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: dark ? 0.10 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: dark ? 0.30 : 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, color: tint, size: 19),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontFamily: AppText.bodyFamily,
                      fontFamilyFallback: AppText.fallback,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  style: TextStyle(
                    fontFamily: AppText.bodyFamily,
                    fontFamilyFallback: AppText.fallback,
                    fontSize: 12,
                    height: 1.38,
                    fontWeight: FontWeight.w500,
                    color: dark ? const Color(0xFFC9D3EF) : const Color(0xFF44506B),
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

// -----------------------------------------------------------------------------
// Actions and feedback

Future<void> runUiAction(
  BuildContext context,
  Future<void> Function() action, {
  String? successMessage,
}) async {
  try {
    await action();
    if (successMessage != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(successMessage)));
    }
  } catch (error) {
    if (!context.mounted) return;
    final message = error is CoreException ? error.toString() : error.toString();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  bool destructive = true,
}) async {
  final l = L.of(context);
  final dark = Theme.of(context).brightness == Brightness.dark;
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          style: TextButton.styleFrom(enabledMouseCursor: SystemMouseCursors.click),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: (destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: AppColors.danger(dark),
                      foregroundColor: Colors.white,
                    )
                  : FilledButton.styleFrom())
              .copyWith(
                mouseCursor: kClickCursor,
              ),
          child: Text(confirmLabel ?? l.delete),
        ),
      ],
    ),
  );
  return result == true;
}

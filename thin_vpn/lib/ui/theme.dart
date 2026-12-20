import 'package:material_ui/material_ui.dart';

/// Brand palette of «Поток» (Flow) — MA Proxy.
///
/// The gradient, the dark tile and the dark background come straight from the
/// brand book.  Everything else is a small set of surface tokens shared by the
/// light and dark themes so every screen uses the same visual language.
class AppColors {
  AppColors._();

  // Brand book.
  static const brandBlue = Color(0xFF2F7BFF);
  static const brandCyan = Color(0xFF3EDCFF);
  static const brandViolet = Color(0xFF9B7BFF);
  static const brandA = Color(0xFF5AA2FF);
  static const tileNavy = Color(0xFF1B2F76);
  static const tileDeep = Color(0xFF0B1544);
  static const tileBlack = Color(0xFF05091D);

  // Brand gradient: #2F7BFF -> #3EDCFF -> #9B7BFF (0 / 0.48 / 1).
  static const brandGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [brandBlue, brandCyan, brandViolet],
    stops: [0.0, 0.48, 1.0],
  );

  static const brandGradientDiagonal = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandBlue, brandCyan, brandViolet],
    stops: [0.0, 0.48, 1.0],
  );

  /// Soft tinted brand gradient used for selected states, icon tiles and the
  /// active navigation pill.  Readable in both themes.
  static LinearGradient tintGradient(bool dark, {double strength = 1.0}) {
    double a(double base) => (base * strength).clamp(0.0, 1.0);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        brandBlue.withValues(alpha: a(dark ? 0.26 : 0.13)),
        brandCyan.withValues(alpha: a(dark ? 0.12 : 0.09)),
        brandViolet.withValues(alpha: a(dark ? 0.20 : 0.12)),
      ],
      stops: const [0.0, 0.52, 1.0],
    );
  }

  /// Brand gradient with a deep navy veil so white text stays readable on top.
  static LinearGradient ctaGradient(bool dark) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const [Color(0xFF2B70F5), Color(0xFF3E86F2), Color(0xFF6C5CF0)]
            : const [Color(0xFF2F7BFF), Color(0xFF3F7FF7), Color(0xFF7D6BF2)],
        stops: const [0.0, 0.48, 1.0],
      );

  // Surfaces.
  static Color bg(bool dark) => dark ? const Color(0xFF05091D) : const Color(0xFFF4F7FF);
  static Color bgSecondary(bool dark) => dark ? const Color(0xFF070C22) : const Color(0xFFEDF2FF);
  static Color card(bool dark) => dark ? const Color(0xFF0C1638) : Colors.white;
  static Color cardRaised(bool dark) => dark ? const Color(0xFF101D48) : Colors.white;
  static Color soft(bool dark) => dark ? const Color(0xFF0A1332) : const Color(0xFFF4F7FF);
  static Color border(bool dark) => dark ? const Color(0xFF22346B) : const Color(0xFFDCE5FA);
  static Color borderStrong(bool dark) => dark ? const Color(0xFF31498F) : const Color(0xFFC5D4F5);
  static Color brandBorder(bool dark) => dark ? const Color(0xFF3B63D9) : const Color(0xFFA9C1FF);

  // Text.
  static Color text(bool dark) => dark ? const Color(0xFFEAF0FF) : const Color(0xFF0C1530);
  static Color muted(bool dark) => dark ? const Color(0xFF93A4CC) : const Color(0xFF5C6A8C);
  static Color faint(bool dark) => dark ? const Color(0xFF6C7CA8) : const Color(0xFF8B97B4);
  static Color accent(bool dark) => dark ? const Color(0xFF7CB8FF) : const Color(0xFF2A63E8);
  static Color onAccent(bool dark) => dark ? const Color(0xFF061230) : Colors.white;

  // Semantic.
  static Color success(bool dark) => dark ? const Color(0xFF3DDC97) : const Color(0xFF12915A);
  static Color warning(bool dark) => dark ? const Color(0xFFFFC14D) : const Color(0xFFC77A00);
  static Color danger(bool dark) => dark ? const Color(0xFFFF6B7A) : const Color(0xFFD6455D);
  static Color onDanger(bool dark) => dark ? const Color(0xFF2A0A10) : Colors.white;

  static Color statusColor(bool dark, {required bool connected, required bool busy, required bool error}) {
    if (connected) return success(dark);
    if (busy) return warning(dark);
    if (error) return danger(dark);
    return muted(dark);
  }

  /// Colour family for a protocol badge.  Falls back to the brand blue.
  static Color protocolColor(String label) {
    final key = label.toLowerCase();
    if (key.startsWith('vless')) return brandBlue;
    if (key.startsWith('vmess')) return const Color(0xFF17A8C9);
    if (key.startsWith('trojan')) return brandViolet;
    if (key.startsWith('shadowsocks')) return const Color(0xFF1FA97A);
    if (key.startsWith('hysteria')) return const Color(0xFFE79A1B);
    if (key.startsWith('tuic')) return const Color(0xFFE0529C);
    if (key.startsWith('wireguard')) return const Color(0xFFD95757);
    if (key.startsWith('anytls')) return const Color(0xFF4E8CF0);
    if (key.startsWith('ssh')) return const Color(0xFF6E7FA8);
    if (key.startsWith('socks')) return const Color(0xFF2F9E9E);
    if (key.startsWith('http')) return const Color(0xFF4D7BD6);
    return brandBlue;
  }

  /// Deterministic accent for app-picker avatars.
  static Color appAccent(String name) {
    const palette = [
      brandBlue,
      brandCyan,
      brandViolet,
      Color(0xFF1FA97A),
      Color(0xFFE79A1B),
      Color(0xFFE0529C),
      Color(0xFFD95757),
      Color(0xFF4E8CF0),
    ];
    if (name.isEmpty) return brandBlue;
    return palette[name.codeUnitAt(0) % palette.length];
  }
}

/// Typography helpers: Bahnschrift for display, digits and the logo lockup;
/// Segoe UI for everything else.
class AppText {
  AppText._();

  static const displayFamily = 'Bahnschrift';
  static const bodyFamily = 'Segoe UI';
  static const fallback = <String>['Segoe UI Variable', 'Segoe UI', 'Arial'];

  /// Tabular, Bahnschrift-set digits for speeds, delays and counters.
  static TextStyle digits({
    double? size,
    FontWeight weight = FontWeight.w700,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: displayFamily,
      fontFamilyFallback: fallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Small letter-spaced caps, like «MAX ANONIM PROXY» in the brand lockup.
  static const motto = TextStyle(
    fontFamily: displayFamily,
    fontFamilyFallback: fallback,
    fontSize: 9.0,
    fontWeight: FontWeight.w700,
    letterSpacing: 2.1,
    height: 1.2,
  );
}

/// Resolves to a hand cursor on desktop when the widget is enabled, and to the
/// basic arrow when it is disabled.  `WidgetStateMouseCursor.adaptiveClickable`
/// resolves to the basic arrow on Windows, so every interactive element opts
/// into this explicitly.
final WidgetStateProperty<MouseCursor?> kClickCursor =
    WidgetStateProperty.resolveWith<MouseCursor?>((states) {
  return states.contains(WidgetState.disabled)
      ? SystemMouseCursors.basic
      : SystemMouseCursors.click;
});

/// Hand cursor for widgets that take a plain [WidgetStateProperty] and have no
/// meaningful disabled state (list rows, switches, chips).
const WidgetStatePropertyAll<MouseCursor> kClickCursorAll =
    WidgetStatePropertyAll<MouseCursor>(SystemMouseCursors.click);

class AppTheme {
  AppTheme._();

  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brandBlue,
      brightness: brightness,
    ).copyWith(
      primary: AppColors.accent(dark),
      onPrimary: dark ? const Color(0xFF04122E) : Colors.white,
      primaryContainer: dark ? const Color(0xFF17306E) : const Color(0xFFE3ECFF),
      onPrimaryContainer: dark ? const Color(0xFFCFE2FF) : const Color(0xFF12307A),
      secondary: dark ? AppColors.brandCyan : const Color(0xFF0E8FB8),
      onSecondary: dark ? const Color(0xFF04222B) : Colors.white,
      secondaryContainer: dark ? const Color(0xFF103A55) : const Color(0xFFDDF5FF),
      onSecondaryContainer: dark ? const Color(0xFFBFEFFF) : const Color(0xFF064A61),
      tertiary: AppColors.brandViolet,
      onTertiary: Colors.white,
      tertiaryContainer: dark ? const Color(0xFF2C2566) : const Color(0xFFEDE7FF),
      onTertiaryContainer: dark ? const Color(0xFFE4DBFF) : const Color(0xFF3D2B8C),
      error: AppColors.danger(dark),
      onError: Colors.white,
      errorContainer: dark ? const Color(0xFF3A1A28) : const Color(0xFFFFE7EB),
      onErrorContainer: dark ? const Color(0xFFFFC9D1) : const Color(0xFF7A1B2B),
      surface: dark ? const Color(0xFF070C22) : Colors.white,
      onSurface: AppColors.text(dark),
      onSurfaceVariant: AppColors.muted(dark),
      outline: dark ? const Color(0xFF3A4C82) : const Color(0xFFB9C6E4),
      outlineVariant: AppColors.border(dark),
      shadow: Colors.black,
      scrim: Colors.black,
      surfaceContainerLowest: dark ? const Color(0xFF05091D) : const Color(0xFFF7F9FF),
      surfaceContainerLow: dark ? const Color(0xFF080F2A) : const Color(0xFFF4F7FF),
      surfaceContainer: dark ? const Color(0xFF0A1332) : const Color(0xFFF0F4FF),
      surfaceContainerHigh: AppColors.card(dark),
      surfaceContainerHighest: dark ? const Color(0xFF142150) : const Color(0xFFEBF0FF),
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: AppText.bodyFamily,
      fontFamilyFallback: AppText.fallback,
      scaffoldBackgroundColor: AppColors.bg(dark),
      canvasColor: AppColors.bg(dark),
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      iconTheme: IconThemeData(color: AppColors.muted(dark), size: 22),
    );

    final t = base.textTheme;
    TextStyle? display(TextStyle? style, {double? size, FontWeight weight = FontWeight.w700, double spacing = -0.6}) {
      return style?.copyWith(
        fontFamily: AppText.displayFamily,
        fontFamilyFallback: AppText.fallback,
        fontSize: size ?? style.fontSize,
        fontWeight: weight,
        letterSpacing: spacing,
        color: scheme.onSurface,
      );
    }

    final textTheme = t
        .copyWith(
          displayLarge: display(t.displayLarge, size: 46, spacing: -1.4),
          displayMedium: display(t.displayMedium, size: 38, spacing: -1.1),
          displaySmall: display(t.displaySmall, size: 32, spacing: -0.9),
          headlineLarge: display(t.headlineLarge, size: 30, spacing: -0.8),
          headlineMedium: display(t.headlineMedium, size: 26, spacing: -0.6),
          headlineSmall: display(t.headlineSmall, size: 23, spacing: -0.4),
          titleLarge: display(t.titleLarge, size: 20, weight: FontWeight.w600, spacing: -0.2),
          titleMedium: t.titleMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1),
          titleSmall: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          bodyLarge: t.bodyLarge?.copyWith(fontSize: 15, height: 1.35),
          bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.35),
          bodySmall: t.bodySmall?.copyWith(fontSize: 12, height: 1.38),
          labelLarge: t.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.1),
          labelMedium: t.labelMedium?.copyWith(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.1),
          labelSmall: t.labelSmall?.copyWith(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    const buttonText = TextStyle(
      fontFamily: AppText.bodyFamily,
      fontFamilyFallback: AppText.fallback,
      fontSize: 13.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
    );
    const buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
      RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    );
    const buttonMin = WidgetStatePropertyAll<Size>(Size(56, 44));
    const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    );

    final filledButtonStyle = ButtonStyle(
      mouseCursor: kClickCursor,
      minimumSize: buttonMin,
      padding: buttonPadding,
      shape: buttonShape,
      elevation: const WidgetStatePropertyAll(0),
      textStyle: const WidgetStatePropertyAll(buttonText),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return dark ? const Color(0xFF22305C) : const Color(0xFFC3D0EE);
        }
        if (states.contains(WidgetState.pressed)) {
          return dark ? const Color(0xFF1F5FE0) : const Color(0xFF1F52C9);
        }
        if (states.contains(WidgetState.hovered)) {
          return dark ? const Color(0xFF4A8DFF) : const Color(0xFF2E6BF0);
        }
        return dark ? const Color(0xFF2F7BFF) : const Color(0xFF2A63E8);
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return dark ? const Color(0xFF8794B8) : Colors.white;
        }
        return Colors.white;
      }),
      overlayColor: const WidgetStatePropertyAll(Colors.white12),
    );

    final textButtonStyle = ButtonStyle(
      mouseCursor: kClickCursor,
      minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
      shape: const WidgetStatePropertyAll<OutlinedBorder>(
        RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
      ),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? AppColors.faint(dark) : AppColors.accent(dark),
      ),
      textStyle: const WidgetStatePropertyAll(TextStyle(
        fontFamily: AppText.bodyFamily,
        fontFamilyFallback: AppText.fallback,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      )),
      overlayColor: const WidgetStatePropertyAll(Color(0x142F7BFF)),
    );

    final outlinedButtonStyle = ButtonStyle(
      mouseCursor: kClickCursor,
      minimumSize: buttonMin,
      padding: buttonPadding,
      shape: buttonShape,
      elevation: const WidgetStatePropertyAll(0),
      textStyle: const WidgetStatePropertyAll(buttonText),
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? AppColors.faint(dark) : AppColors.accent(dark),
      ),
      side: WidgetStateProperty.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.hovered)
              ? AppColors.accent(dark).withValues(alpha: 0.8)
              : AppColors.borderStrong(dark),
        ),
      ),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.hovered)
            ? AppColors.brandBlue.withValues(alpha: dark ? 0.10 : 0.06)
            : Colors.transparent,
      ),
      overlayColor: const WidgetStatePropertyAll(Color(0x142F7BFF)),
    );

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      hoverColor: AppColors.brandBlue.withValues(alpha: dark ? 0.08 : 0.05),
      focusColor: AppColors.brandBlue.withValues(alpha: 0.14),
      iconButtonTheme: IconButtonThemeData(style: ButtonStyle(mouseCursor: kClickCursor)),
      filledButtonTheme: FilledButtonThemeData(style: filledButtonStyle),
      elevatedButtonTheme: ElevatedButtonThemeData(style: filledButtonStyle),
      textButtonTheme: TextButtonThemeData(style: textButtonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedButtonStyle),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.soft(dark),
        hintStyle: TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: AppColors.faint(dark),
        ),
        prefixIconColor: AppColors.muted(dark),
        suffixIconColor: AppColors.muted(dark),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.border(dark)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: dark ? const Color(0xFF5AA2FF) : AppColors.brandBlue,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.danger(dark)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.danger(dark), width: 1.6),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.border(dark),
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dark ? const Color(0xFF0D1840) : Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: dark ? AppColors.borderStrong(dark) : const Color(0xFFE3EAF8)),
        ),
        barrierColor: dark ? Colors.black.withValues(alpha: 0.62) : const Color(0xFF0A1540).withValues(alpha: 0.35),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
        clipBehavior: Clip.antiAlias,
        titleTextStyle: TextStyle(
          fontFamily: AppText.displayFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 21,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
        contentTextStyle: TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 13.5,
          height: 1.4,
          color: AppColors.muted(dark),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? const Color(0xFF0C1740) : Colors.white,
        modalBackgroundColor: dark ? const Color(0xFF0C1740) : Colors.white,
        modalBarrierColor: dark ? Colors.black.withValues(alpha: 0.62) : const Color(0xFF0A1540).withValues(alpha: 0.35),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: false,
        dragHandleColor: AppColors.muted(dark).withValues(alpha: 0.5),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      switchTheme: SwitchThemeData(
        mouseCursor: kClickCursorAll,
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return dark ? const Color(0xFF8794B8) : const Color(0xFFB0BBD6);
          }
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return dark ? const Color(0xFF1B2A55) : const Color(0xFFDCE4F5);
          }
          if (states.contains(WidgetState.selected)) {
            return dark ? const Color(0xFF2F7BFF) : const Color(0xFF2A63E8);
          }
          return dark ? const Color(0xFF1C2A55) : const Color(0xFFD6E0F5);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return dark ? const Color(0xFF31498F) : const Color(0xFFC5D4F5);
        }),
        overlayColor: WidgetStatePropertyAll(AppColors.brandBlue.withValues(alpha: 0.12)),
        padding: const EdgeInsets.symmetric(horizontal: 2),
      ),
      listTileTheme: ListTileThemeData(
        mouseCursor: kClickCursorAll,
        iconColor: AppColors.muted(dark),
        textColor: scheme.onSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        minLeadingWidth: 24,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        titleTextStyle: TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 12,
          height: 1.35,
          color: AppColors.muted(dark),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFF182A5C) : const Color(0xFF101B44),
        elevation: 0,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        contentTextStyle: const TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
        actionTextColor: const Color(0xFF8FD0FF),
        showCloseIcon: false,
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF16234F) : const Color(0xFF101B44),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        textStyle: const TextStyle(
          fontFamily: AppText.bodyFamily,
          fontFamilyFallback: AppText.fallback,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(8),
        crossAxisMargin: 2,
        mainAxisMargin: 4,
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) || states.contains(WidgetState.dragged)) {
            return AppColors.brandBlue.withValues(alpha: 0.65);
          }
          return AppColors.muted(dark).withValues(alpha: 0.38);
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.brandBlue,
        circularTrackColor: dark ? const Color(0xFF243770) : const Color(0xFFDCE6FA),
        linearTrackColor: dark ? const Color(0xFF243770) : const Color(0xFFDCE6FA),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.accent(dark),
        selectionColor: AppColors.brandBlue.withValues(alpha: 0.28),
        selectionHandleColor: AppColors.brandBlue,
      ),
    );
  }
}

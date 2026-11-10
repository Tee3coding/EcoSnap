import 'package:flutter/material.dart';

// The EcoSnap look. Green is the brand and the main action, amber is only for points and rewards,
// red only for danger, blue only for information. The mockups in design/ show every screen.

// Extra colours that Material's ColorScheme has no slot for. Read them with context.colors.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color success;
  final Color successSoft;
  final Color warn;
  final Color warnSoft;
  final Color info;
  final Color infoSoft;
  final Color accent; // points and rewards
  final Color accentSoft;
  final Color accentDark;
  final Color dangerSoft;
  final Color danger;
  final Color surfaceAlt;
  final Color line;
  final Color muted;
  final Color faint;
  final Color heroStart;
  final Color heroEnd;

  const AppColors({
    required this.success,
    required this.successSoft,
    required this.warn,
    required this.warnSoft,
    required this.info,
    required this.infoSoft,
    required this.accent,
    required this.accentSoft,
    required this.accentDark,
    required this.dangerSoft,
    required this.danger,
    required this.surfaceAlt,
    required this.line,
    required this.muted,
    required this.faint,
    required this.heroStart,
    required this.heroEnd,
  });

  static const light = AppColors(
    success: Color(0xFF1F7A4D),
    successSoft: Color(0xFFDDF0E4),
    warn: Color(0xFFB86E00),
    warnSoft: Color(0xFFFFF0D2),
    info: Color(0xFF2F6FDE),
    infoSoft: Color(0xFFE2ECFC),
    accent: Color(0xFFF2A93B),
    accentSoft: Color(0xFFFDF0D5),
    accentDark: Color(0xFF9A5B00),
    dangerSoft: Color(0xFFFBE4E4),
    danger: Color(0xFFD64545),
    surfaceAlt: Color(0xFFEBF1EC),
    line: Color(0xFFE1E9E2),
    muted: Color(0xFF5A6B61),
    faint: Color(0xFF8A9990),
    heroStart: Color(0xFF1F7A4D),
    heroEnd: Color(0xFF155C39),
  );

  static const dark = AppColors(
    success: Color(0xFF52C48A),
    successSoft: Color(0xFF1F3A2C),
    warn: Color(0xFFF5B83D),
    warnSoft: Color(0xFF3A2D12),
    info: Color(0xFF7AA7FF),
    infoSoft: Color(0xFF1B2B4A),
    accent: Color(0xFFF5B83D),
    accentSoft: Color(0xFF3A2D12),
    accentDark: Color(0xFFF5B83D),
    dangerSoft: Color(0xFF3D1F1F),
    danger: Color(0xFFE5484D),
    surfaceAlt: Color(0xFF1E3027),
    line: Color(0xFF2A3D33),
    muted: Color(0xFF9DB0A5),
    faint: Color(0xFF6F8479),
    heroStart: Color(0xFF2E8B5E),
    heroEnd: Color(0xFF1B5B3D),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => other is AppColors ? (t < 0.5 ? this : other) : this;
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

class AppTheme {
  static const double cardRadius = 22;
  static const double inputRadius = 14;

  static ThemeData light() => _build(
        Brightness.light,
        AppColors.light,
        const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFF1F7A4D),
          onPrimary: Colors.white,
          primaryContainer: Color(0xFFDDF0E4),
          onPrimaryContainer: Color(0xFF155C39),
          secondary: Color(0xFFF2A93B),
          onSecondary: Color(0xFF2A1B00),
          secondaryContainer: Color(0xFFDDF0E4), // tonal buttons are green; amber is only for points and rewards
          onSecondaryContainer: Color(0xFF155C39),
          tertiary: Color(0xFF2F6FDE),
          onTertiary: Colors.white,
          error: Color(0xFFD64545),
          onError: Colors.white,
          errorContainer: Color(0xFFFBE4E4),
          onErrorContainer: Color(0xFFD64545),
          surface: Colors.white,
          onSurface: Color(0xFF16251C),
          onSurfaceVariant: Color(0xFF5A6B61),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: Color(0xFFF4F7F3),
          surfaceContainer: Color(0xFFEFF4F0),
          surfaceContainerHigh: Color(0xFFEBF1EC),
          surfaceContainerHighest: Color(0xFFEBF1EC),
          outline: Color(0xFF8A9990),
          outlineVariant: Color(0xFFE1E9E2),
          shadow: Color(0xFF143223),
        ),
        const Color(0xFFF4F7F3),
      );

  static ThemeData dark() => _build(
        Brightness.dark,
        AppColors.dark,
        const ColorScheme(
          brightness: Brightness.dark,
          primary: Color(0xFF52C48A),
          onPrimary: Color(0xFF0B2016),
          primaryContainer: Color(0xFF1F3A2C),
          onPrimaryContainer: Color(0xFF9FE3C0),
          secondary: Color(0xFFF5B83D),
          onSecondary: Color(0xFF2A1B00),
          secondaryContainer: Color(0xFF1F3A2C),
          onSecondaryContainer: Color(0xFF9FE3C0),
          tertiary: Color(0xFF7AA7FF),
          onTertiary: Color(0xFF0A1B3A),
          error: Color(0xFFFF7B7B),
          onError: Color(0xFF3A0B0B),
          errorContainer: Color(0xFF3D1F1F),
          onErrorContainer: Color(0xFFFF7B7B),
          surface: Color(0xFF17251D),
          onSurface: Color(0xFFE8F1EB),
          onSurfaceVariant: Color(0xFF9DB0A5),
          surfaceContainerLowest: Color(0xFF0F1A14),
          surfaceContainerLow: Color(0xFF13201A),
          surfaceContainer: Color(0xFF1A2A21),
          surfaceContainerHigh: Color(0xFF1E3027),
          surfaceContainerHighest: Color(0xFF1E3027),
          outline: Color(0xFF6F8479),
          outlineVariant: Color(0xFF2A3D33),
          shadow: Colors.black,
        ),
        const Color(0xFF0F1A14),
      );

  static ThemeData _build(Brightness b, AppColors c, ColorScheme s, Color background) {
    final dark = b == Brightness.dark;
    final base = ThemeData(
      brightness: b,
      colorScheme: s,
      useMaterial3: true,
      fontFamily: 'Segoe UI', // the mockups use it; devices without it fall back to Roboto
      fontFamilyFallback: const ['Roboto', 'Helvetica Neue', 'Arial'],
    );
    final text = base.textTheme
        .apply(bodyColor: s.onSurface, displayColor: s.onSurface)
        .copyWith(
          headlineMedium: TextStyle(color: s.onSurface, fontSize: 30, fontWeight: FontWeight.w800),
          headlineSmall: TextStyle(color: s.onSurface, fontSize: 26, fontWeight: FontWeight.w800),
          titleLarge: TextStyle(color: s.onSurface, fontSize: 20, fontWeight: FontWeight.w700),
          titleMedium: TextStyle(color: s.onSurface, fontSize: 17, fontWeight: FontWeight.w700),
          titleSmall: TextStyle(color: s.onSurface, fontSize: 15, fontWeight: FontWeight.w700),
          bodyMedium: TextStyle(color: s.onSurface, fontSize: 14.5),
          bodySmall: TextStyle(fontSize: 12.5, color: c.muted),
          labelLarge: TextStyle(color: s.onSurface, fontSize: 15, fontWeight: FontWeight.w600),
        );

    OutlineInputBorder border(Color color, [double w = 1.5]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: color, width: w),
        );

    const stadium = StadiumBorder();

    return base.copyWith(
      extensions: [c],
      scaffoldBackgroundColor: background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: s.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: s.surface,
        elevation: dark ? 0 : 1.5,
        shadowColor: s.shadow.withValues(alpha: 0.12),
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: dark ? BorderSide(color: c.line) : BorderSide.none,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(c.line),
        enabledBorder: border(c.line),
        focusedBorder: border(s.primary, 2),
        errorBorder: border(s.error),
        focusedErrorBorder: border(s.error, 2),
        disabledBorder: border(c.line),
        labelStyle: TextStyle(color: c.muted),
        hintStyle: TextStyle(color: c.faint),
        helperStyle: TextStyle(color: c.muted, fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: stadium,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          textStyle: text.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(minimumSize: const Size(64, 48), shape: stadium, textStyle: text.labelLarge),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: stadium,
          side: BorderSide(color: s.primary, width: 1.5),
          foregroundColor: s.primary,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: stadium,
          minimumSize: const Size(48, 44),
          foregroundColor: s.primary,
          textStyle: text.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(44, 44))),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: s.primary,
        foregroundColor: s.onPrimary,
        shape: stadium,
        extendedTextStyle: text.labelLarge,
      ),
      chipTheme: ChipThemeData(
        shape: stadium,
        side: BorderSide.none,
        backgroundColor: c.surfaceAlt,
        labelStyle: TextStyle(color: s.onSurface, fontWeight: FontWeight.w600, fontSize: 13),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: s.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        titleTextStyle: text.titleLarge,
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dark ? const Color(0xFFE8F1EB) : const Color(0xFF16251C),
        contentTextStyle: TextStyle(color: dark ? const Color(0xFF16251C) : Colors.white, fontSize: 14),
        actionTextColor: dark ? const Color(0xFF155C39) : const Color(0xFF7FE0AE),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: s.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: s.primaryContainer,
        labelTextStyle: WidgetStatePropertyAll(TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.muted)),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: s.surface,
        indicatorColor: s.primaryContainer,
        selectedIconTheme: IconThemeData(color: s.primary),
        selectedLabelTextStyle: TextStyle(color: s.primary, fontWeight: FontWeight.w700, fontSize: 12),
        unselectedLabelTextStyle: TextStyle(color: c.muted, fontSize: 12),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: c.surfaceAlt,
          foregroundColor: c.muted,
          selectedBackgroundColor: s.surface,
          selectedForegroundColor: s.primary,
          side: BorderSide.none,
          shape: stadium,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
            (st) => st.contains(WidgetState.selected) ? s.primary : (dark ? c.line : const Color(0xFFCBD6CE))),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.muted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: s.primary, linearTrackColor: c.surfaceAlt),
      popupMenuTheme: PopupMenuThemeData(
        color: s.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: dark ? const Color(0xFFE8F1EB) : const Color(0xFF16251C), borderRadius: BorderRadius.circular(8)),
        textStyle: TextStyle(color: dark ? const Color(0xFF16251C) : Colors.white, fontSize: 12),
      ),
    );
  }
}

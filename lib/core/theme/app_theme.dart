import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_tokens.dart';

class SabkeTheme {
  const SabkeTheme._();

  static ThemeData light() => _build(SabkeColors.light, Brightness.light);
  static ThemeData dark() => _build(SabkeColors.dark, Brightness.dark);

  static ThemeData _build(SabkeColors c, Brightness brightness) {
    final baseText = GoogleFonts.plusJakartaSansTextTheme(
      brightness == Brightness.dark
          ? ThemeData.dark().textTheme
          : ThemeData.light().textTheme,
    );

    final textTheme = baseText.copyWith(
      displaySmall: baseText.displaySmall?.copyWith(
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.9,
        height: 1.08,
        color: c.ink,
      ),
      headlineSmall: baseText.headlineSmall?.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        height: 1.18,
        color: c.ink,
      ),
      titleMedium: baseText.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        color: c.ink,
      ),
      titleSmall: baseText.titleSmall?.copyWith(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: c.ink,
      ),
      bodyMedium: baseText.bodyMedium?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.4,
        color: c.ink,
      ),
      bodySmall: baseText.bodySmall?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: c.inkSecondary,
      ),
      labelMedium: baseText.labelMedium?.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.1,
        color: c.ink,
      ),
      labelSmall: baseText.labelSmall?.copyWith(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.65,
        color: c.inkMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.canvas,
      canvasColor: c.canvas,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.brand,
        onPrimary: c.brandInk,
        secondary: c.ink,
        onSecondary: c.surface,
        error: c.danger,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.ink,
        surfaceContainerHighest: c.surfaceSunken,
        outline: c.border,
      ),
      extensions: [c],
      textTheme: textTheme,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.canvas,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.headlineSmall,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: c.isDark ? const Color(0xFF1F2937) : const Color(0xFF111827),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceSunken,
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        hintStyle: textTheme.bodyMedium?.copyWith(color: c.inkMuted),
        labelStyle: textTheme.bodySmall?.copyWith(color: c.inkSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          borderSide: BorderSide(color: c.border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          borderSide: BorderSide(color: c.border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          borderSide: BorderSide(color: c.brand, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          borderSide: BorderSide(color: c.danger, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SabkeRadii.control),
          borderSide: BorderSide(color: c.danger, width: 1.6),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        modalBarrierColor: Colors.black.withValues(alpha: 0.44),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(SabkeRadii.sheet)),
        ),
      ),
    );
  }

  /// Crisp tabular numeric style for prices, countdown timers, UTRs & order codes.
  static TextStyle mono(
    BuildContext context, {
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.3,
  }) {
    final c = context.colors;
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? c.ink,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Strict monospace style strictly for technical IDs (UTRs, SKU codes, order codes).
  static TextStyle code(
    BuildContext context, {
    double fontSize = 12.5,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = 0.2,
  }) {
    final c = context.colors;
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? c.ink,
      letterSpacing: letterSpacing,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}

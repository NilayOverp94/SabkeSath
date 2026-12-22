import 'package:material_ui/material_ui.dart';

/// SabkeSath Production Design Tokens.
///
/// Aesthetic: Crisp consumer quick-commerce craft (Blinkit × Instamart × Apple Retail).
/// - Clean porcelain `#F4F5F7` canvas with elevated pure-white cards & soft shadows
/// - Iconic fresh market green `#0C831F` + rich charcoal `#111827` + tangerine `#EA580C`
/// - Zero purple/violet, zero neon AI gradients, zero glassmorphism blur slop
@immutable
class SabkeColors extends ThemeExtension<SabkeColors> {
  const SabkeColors({
    required this.canvas,
    required this.surface,
    required this.surfaceSunken,
    required this.surfaceTint,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.brand,
    required this.brandPressed,
    required this.brandSoft,
    required this.brandInk,
    required this.amber,
    required this.amberFill,
    required this.amberSoft,
    required this.danger,
    required this.dangerSoft,
    required this.heroSurface,
    required this.heroInk,
    required this.heroMuted,
    required this.shadow,
    required this.isDark,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSunken;
  final Color surfaceTint;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color brand;
  final Color brandPressed;
  final Color brandSoft;
  final Color brandInk;
  final Color amber;
  final Color amberFill;
  final Color amberSoft;
  final Color danger;
  final Color dangerSoft;
  final Color heroSurface;
  final Color heroInk;
  final Color heroMuted;
  final Color shadow;
  final bool isDark;

  static const light = SabkeColors(
    canvas: Color(0xFFF4F5F7),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF1F3F5),
    surfaceTint: Color(0xFFF8F9FA),
    border: Color(0xFFE8EAEE),
    borderStrong: Color(0xFFD1D5DB),
    ink: Color(0xFF111827),
    inkSecondary: Color(0xFF4B5563),
    inkMuted: Color(0xFF9CA3AF),
    brand: Color(0xFF0C831F),
    brandPressed: Color(0xFF096818),
    brandSoft: Color(0xFFECFDF3),
    brandInk: Color(0xFFFFFFFF),
    amber: Color(0xFFEA580C),
    amberFill: Color(0xFFF97316),
    amberSoft: Color(0xFFFFF7ED),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFEF2F2),
    heroSurface: Color(0xFF111827),
    heroInk: Color(0xFFFFFFFF),
    heroMuted: Color(0xFF9CA3AF),
    shadow: Color(0x0D101828),
    isDark: false,
  );

  static const dark = SabkeColors(
    canvas: Color(0xFF0B0E12),
    surface: Color(0xFF14181F),
    surfaceSunken: Color(0xFF1C212A),
    surfaceTint: Color(0xFF181D25),
    border: Color(0xFF242A35),
    borderStrong: Color(0xFF353D4B),
    ink: Color(0xFFF9FAFB),
    inkSecondary: Color(0xFFA6B0BF),
    inkMuted: Color(0xFF6B7485),
    brand: Color(0xFF16A34A),
    brandPressed: Color(0xFF15803D),
    brandSoft: Color(0xFF0F2B1A),
    brandInk: Color(0xFFFFFFFF),
    amber: Color(0xFFFB923C),
    amberFill: Color(0xFFF97316),
    amberSoft: Color(0xFF2D1B0E),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF2D1414),
    heroSurface: Color(0xFF1B212C),
    heroInk: Color(0xFFF9FAFB),
    heroMuted: Color(0xFF94A3B8),
    shadow: Color(0x33000000),
    isDark: true,
  );

  List<BoxShadow> get cardShadow => isDark
      ? const []
      : [
          BoxShadow(
            color: shadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: shadow.withValues(alpha: 0.03),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ];

  List<BoxShadow> get floatingShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ];

  @override
  SabkeColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSunken,
    Color? surfaceTint,
    Color? border,
    Color? borderStrong,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? brand,
    Color? brandPressed,
    Color? brandSoft,
    Color? brandInk,
    Color? amber,
    Color? amberFill,
    Color? amberSoft,
    Color? danger,
    Color? dangerSoft,
    Color? heroSurface,
    Color? heroInk,
    Color? heroMuted,
    Color? shadow,
    bool? isDark,
  }) {
    return SabkeColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      surfaceTint: surfaceTint ?? this.surfaceTint,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      brand: brand ?? this.brand,
      brandPressed: brandPressed ?? this.brandPressed,
      brandSoft: brandSoft ?? this.brandSoft,
      brandInk: brandInk ?? this.brandInk,
      amber: amber ?? this.amber,
      amberFill: amberFill ?? this.amberFill,
      amberSoft: amberSoft ?? this.amberSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      heroSurface: heroSurface ?? this.heroSurface,
      heroInk: heroInk ?? this.heroInk,
      heroMuted: heroMuted ?? this.heroMuted,
      shadow: shadow ?? this.shadow,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  SabkeColors lerp(ThemeExtension<SabkeColors>? other, double t) {
    if (other is! SabkeColors) return this;
    return SabkeColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      surfaceTint: Color.lerp(surfaceTint, other.surfaceTint, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandPressed: Color.lerp(brandPressed, other.brandPressed, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      brandInk: Color.lerp(brandInk, other.brandInk, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      amberFill: Color.lerp(amberFill, other.amberFill, t)!,
      amberSoft: Color.lerp(amberSoft, other.amberSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      heroSurface: Color.lerp(heroSurface, other.heroSurface, t)!,
      heroInk: Color.lerp(heroInk, other.heroInk, t)!,
      heroMuted: Color.lerp(heroMuted, other.heroMuted, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension SabkeContextX on BuildContext {
  SabkeColors get colors => Theme.of(this).extension<SabkeColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

class SabkeRadii {
  const SabkeRadii._();
  static const double chip = 10;
  static const double control = 14;
  static const double card = 18;
  static const double hero = 22;
  static const double sheet = 26;
  static const double pill = 999;
}

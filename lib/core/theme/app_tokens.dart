import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for SabkeSath.
///
/// Anti-slop discipline:
/// - Zero purple/violet hues
/// - Zero decorative gradients or blur orbs
/// - Warm paper canvas, crisp 1px hairline borders, charcoal ink, deep pine accent
@immutable
class SabkeColors extends ThemeExtension<SabkeColors> {
  const SabkeColors({
    required this.canvas,
    required this.surface,
    required this.surfaceSunken,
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
    required this.isDark,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceSunken;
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
  final bool isDark;

  static const light = SabkeColors(
    canvas: Color(0xFFF6F5F1),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFECEAE3),
    border: Color(0xFFE2DFD7),
    borderStrong: Color(0xFFCBC6BA),
    ink: Color(0xFF161614),
    inkSecondary: Color(0xFF57554E),
    inkMuted: Color(0xFF858279),
    brand: Color(0xFF0E5A3E),
    brandPressed: Color(0xFF0A4630),
    brandSoft: Color(0xFFE7F2EC),
    brandInk: Color(0xFFFFFFFF),
    amber: Color(0xFFB45309),
    amberFill: Color(0xFFF59E0B),
    amberSoft: Color(0xFFFEF3C7),
    danger: Color(0xFFB43422),
    dangerSoft: Color(0xFFFBEAE7),
    isDark: false,
  );

  static const dark = SabkeColors(
    canvas: Color(0xFF111110),
    surface: Color(0xFF191917),
    surfaceSunken: Color(0xFF232320),
    border: Color(0xFF2C2C28),
    borderStrong: Color(0xFF3E3E38),
    ink: Color(0xFFF2F0EA),
    inkSecondary: Color(0xFFA4A198),
    inkMuted: Color(0xFF6F6D65),
    brand: Color(0xFF229A6A),
    brandPressed: Color(0xFF1B8057),
    brandSoft: Color(0xFF142A21),
    brandInk: Color(0xFFFFFFFF),
    amber: Color(0xFFF0A23B),
    amberFill: Color(0xFFD98A1F),
    amberSoft: Color(0xFF2E2211),
    danger: Color(0xFFE25B47),
    dangerSoft: Color(0xFF2F1714),
    isDark: true,
  );

  @override
  SabkeColors copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceSunken,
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
    bool? isDark,
  }) {
    return SabkeColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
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
  static const double chip = 8;
  static const double control = 12;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;
}

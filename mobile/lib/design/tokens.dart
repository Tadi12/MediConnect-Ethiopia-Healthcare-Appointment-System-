import 'package:flutter/material.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brand,
    required this.onBrand,
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderControl,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.selected,
    required this.danger,
    required this.success,
    required this.warning,
    required this.overlay,
    required this.scrim,
  });

  final Color brand, onBrand;
  final Color bg, surface1, surface2, surface3;
  final Color borderSubtle, borderStrong, borderControl;
  final Color text1, text2, text3;
  final Color selected;
  final Color danger, success, warning;
  final Color overlay, scrim;

  static const light = AppColors(
    brand: Color(0xFF0E7490),
    onBrand: Color(0xFFFFFFFF),
    bg: Color(0xFFFFFFFF),
    surface1: Color(0xFFF7F7F7),
    surface2: Color(0xFFEEEEEE),
    surface3: Color(0xFFE4E4E4),
    borderSubtle: Color(0xFFE4E4E4),
    borderStrong: Color(0xFFC4C4C4),
    borderControl: Color(0xFF767676),
    text1: Color(0xFF111111),
    text2: Color(0xFF525252),
    text3: Color(0xFF666666),
    selected: Color(0xFFEBEBEB),
    danger: Color(0xFFC81E1E),
    success: Color(0xFF166534),
    warning: Color(0xFF9A4A00),
    overlay: Color(0x14111111),
    scrim: Color(0x8C000000),
  );

  static const dark = AppColors(
    brand: Color(0xFF22D3EE),
    onBrand: Color(0xFF0A0A0A),
    bg: Color(0xFF0A0A0A),
    surface1: Color(0xFF141414),
    surface2: Color(0xFF1E1E1E),
    surface3: Color(0xFF282828),
    borderSubtle: Color(0xFF262626),
    borderStrong: Color(0xFF3D3D3D),
    borderControl: Color(0xFF737373),
    text1: Color(0xFFF5F5F5),
    text2: Color(0xFFB3B3B3),
    text3: Color(0xFF949494),
    selected: Color(0xFF262626),
    danger: Color(0xFFF87171),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    overlay: Color(0x14F5F5F5),
    scrim: Color(0xB3000000),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brand: l(brand, other.brand),
      onBrand: l(onBrand, other.onBrand),
      bg: l(bg, other.bg),
      surface1: l(surface1, other.surface1),
      surface2: l(surface2, other.surface2),
      surface3: l(surface3, other.surface3),
      borderSubtle: l(borderSubtle, other.borderSubtle),
      borderStrong: l(borderStrong, other.borderStrong),
      borderControl: l(borderControl, other.borderControl),
      text1: l(text1, other.text1),
      text2: l(text2, other.text2),
      text3: l(text3, other.text3),
      selected: l(selected, other.selected),
      danger: l(danger, other.danger),
      success: l(success, other.success),
      warning: l(warning, other.warning),
      overlay: l(overlay, other.overlay),
      scrim: l(scrim, other.scrim),
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

abstract final class Space {
  static const double s2 = 2,
      s4 = 4,
      s8 = 8,
      s12 = 12,
      s16 = 16,
      s20 = 20,
      s24 = 24,
      s32 = 32,
      s40 = 40,
      s48 = 48,
      s64 = 64;
}

abstract final class Radii {
  static const double smValue = 8, mdValue = 12, lgValue = 16;
  static const sm = BorderRadius.all(Radius.circular(smValue));
  static const md = BorderRadius.all(Radius.circular(mdValue));
  static const lg = BorderRadius.all(Radius.circular(lgValue));
}

abstract final class AppShadow {
  static const s1 = [
    BoxShadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1)),
  ];
  static const s2 = [
    BoxShadow(
      color: Color(0x2E000000),
      blurRadius: 24,
      offset: Offset(0, 8),
      spreadRadius: -4,
    ),
  ];
}

abstract final class AppMotion {
  static const ease = Cubic(0.16, 1, 0.3, 1);
  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 400);
}

abstract final class AppType {
  static const tabular = [FontFeature.tabularFigures()];
}

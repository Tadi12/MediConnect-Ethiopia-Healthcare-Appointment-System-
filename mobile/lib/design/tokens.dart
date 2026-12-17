import 'package:material_ui/material_ui.dart';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brand,
    required this.onBrand,
    required this.brandNavy,
    required this.brandCyan,
    required this.secondary,
    required this.onSecondary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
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
    required this.errorContainer,
    required this.onErrorContainer,
    required this.success,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.overlay,
    required this.scrim,
  });

  final Color brand, onBrand;
  final Color brandNavy, brandCyan;
  final Color secondary, onSecondary;
  final Color primaryContainer, onPrimaryContainer;
  final Color secondaryContainer, onSecondaryContainer;
  final Color bg, surface1, surface2, surface3;
  final Color borderSubtle, borderStrong, borderControl;
  final Color text1, text2, text3;
  final Color selected;
  final Color danger, errorContainer, onErrorContainer;
  final Color success, successContainer, onSuccessContainer;
  final Color warning, warningContainer, onWarningContainer;
  final Color overlay, scrim;

  // MediConnect Ethiopia Design System — Light Tokens
  static const light = AppColors(
    brand: Color(0xFF00877F),
    onBrand: Color(0xFFFFFFFF),
    brandNavy: Color(0xFF006F68),
    brandCyan: Color(0xFF26A69A),
    secondary: Color(0xFF14A89A),
    onSecondary: Color(0xFF00201D),
    primaryContainer: Color(0xFFE6F4F2),
    onPrimaryContainer: Color(0xFF006F68),
    secondaryContainer: Color(0xFFB3FFF3),
    onSecondaryContainer: Color(0xFF003732),
    bg: Color(0xFFF4F6FB),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFEBF1FE),
    surface3: Color(0xFFDCE3EF),
    borderSubtle: Color(0xFFE5EAF0),
    borderStrong: Color(0xFFA0AEC0),
    borderControl: Color(0xFF717782),
    text1: Color(0xFF192B45),
    text2: Color(0xFF4B586E),
    text3: Color(0xFF6B778C),
    selected: Color(0xFFE6F4F2),
    danger: Color(0xFFBA1A1A),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF410002),
    success: Color(0xFF12883E),
    successContainer: Color(0xFFC5FFC8),
    onSuccessContainer: Color(0xFF002109),
    warning: Color(0xFFB36206),
    warningContainer: Color(0xFFFFEDE3),
    onWarningContainer: Color(0xFF2F1500),
    overlay: Color(0x1F172B4D),
    scrim: Color(0x660B1526),
  );

  // Google Stitch MediConnect Ethiopia Design System — Dark Tokens
  static const dark = AppColors(
    brand: Color(0xFF80CBC4),
    onBrand: Color(0xFF00332E),
    brandNavy: Color(0xFF004D40),
    brandCyan: Color(0xFF26A69A),
    secondary: Color(0xFF3BBEAF),
    onSecondary: Color(0xFF00201D),
    primaryContainer: Color(0xFF004D40),
    onPrimaryContainer: Color(0xFFB2DFDB),
    secondaryContainer: Color(0xFF005049),
    onSecondaryContainer: Color(0xFFB3FFF3),
    bg: Color(0xFF0B1526),
    surface1: Color(0xFF151C25),
    surface2: Color(0xFF2A313A),
    surface3: Color(0xFF414751),
    borderSubtle: Color(0xFF414751),
    borderStrong: Color(0xFF64748B),
    borderControl: Color(0xFF8A919D),
    text1: Color(0xFFEDF0FF),
    text2: Color(0xFFC0C7D3),
    text3: Color(0xFF8A919D),
    selected: Color(0xFF004D40),
    danger: Color(0xFFCF6161),
    errorContainer: Color(0xFF5C0005),
    onErrorContainer: Color(0xFFFFDAD6),
    success: Color(0xFF43C265),
    successContainer: Color(0xFF003914),
    onSuccessContainer: Color(0xFFC5FFC8),
    warning: Color(0xFFFA9129),
    warningContainer: Color(0xFF4A2300),
    onWarningContainer: Color(0xFFFFEDE3),
    overlay: Color(0x33000000),
    scrim: Color(0xAA000000),
  );

  // High contrast light — maximum legibility for low-vision users.
  static const highContrastLight = AppColors(
    brand: Color(0xFF00695C),
    onBrand: Color(0xFFFFFFFF),
    brandNavy: Color(0xFF000000),
    brandCyan: Color(0xFF00695C),
    secondary: Color(0xFF00513F),
    onSecondary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFFFFFFF),
    onPrimaryContainer: Color(0xFF000000),
    secondaryContainer: Color(0xFFFFFFFF),
    onSecondaryContainer: Color(0xFF000000),
    bg: Color(0xFFFFFFFF),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFF2F2F2),
    surface3: Color(0xFFE0E0E0),
    borderSubtle: Color(0xFF767676),
    borderStrong: Color(0xFF000000),
    borderControl: Color(0xFF000000),
    text1: Color(0xFF000000),
    text2: Color(0xFF1A1A1A),
    text3: Color(0xFF333333),
    selected: Color(0xFFE0E0E0),
    danger: Color(0xFF9E0000),
    errorContainer: Color(0xFFF2F2F2),
    onErrorContainer: Color(0xFF000000),
    success: Color(0xFF005C2B),
    successContainer: Color(0xFFF2F2F2),
    onSuccessContainer: Color(0xFF000000),
    warning: Color(0xFF6B3A00),
    warningContainer: Color(0xFFF2F2F2),
    onWarningContainer: Color(0xFF000000),
    overlay: Color(0x1F000000),
    scrim: Color(0x99000000),
  );

  // High contrast dark — deep black surfaces with bright, legible text.
  static const highContrastDark = AppColors(
    brand: Color(0xFF80CBC4),
    onBrand: Color(0xFF00332E),
    brandNavy: Color(0xFF80CBC4),
    brandCyan: Color(0xFF80CBC4),
    secondary: Color(0xFF7BFFC4),
    onSecondary: Color(0xFF00120B),
    primaryContainer: Color(0xFF1A1A1A),
    onPrimaryContainer: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFF1A1A1A),
    onSecondaryContainer: Color(0xFFFFFFFF),
    bg: Color(0xFF000000),
    surface1: Color(0xFF0A0A0A),
    surface2: Color(0xFF1A1A1A),
    surface3: Color(0xFF2A2A2A),
    borderSubtle: Color(0xFF9A9A9A),
    borderStrong: Color(0xFFFFFFFF),
    borderControl: Color(0xFFFFFFFF),
    text1: Color(0xFFFFFFFF),
    text2: Color(0xFFE6E6E6),
    text3: Color(0xFFCCCCCC),
    selected: Color(0xFF2A2A2A),
    danger: Color(0xFFFF9B9B),
    errorContainer: Color(0xFF1A1A1A),
    onErrorContainer: Color(0xFFFFFFFF),
    success: Color(0xFF7BFFA8),
    successContainer: Color(0xFF1A1A1A),
    onSuccessContainer: Color(0xFFFFFFFF),
    warning: Color(0xFFFFC46B),
    warningContainer: Color(0xFF1A1A1A),
    onWarningContainer: Color(0xFFFFFFFF),
    overlay: Color(0x33FFFFFF),
    scrim: Color(0xCC000000),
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
      brandNavy: l(brandNavy, other.brandNavy),
      brandCyan: l(brandCyan, other.brandCyan),
      secondary: l(secondary, other.secondary),
      onSecondary: l(onSecondary, other.onSecondary),
      primaryContainer: l(primaryContainer, other.primaryContainer),
      onPrimaryContainer: l(onPrimaryContainer, other.onPrimaryContainer),
      secondaryContainer: l(secondaryContainer, other.secondaryContainer),
      onSecondaryContainer: l(onSecondaryContainer, other.onSecondaryContainer),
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
      errorContainer: l(errorContainer, other.errorContainer),
      onErrorContainer: l(onErrorContainer, other.onErrorContainer),
      success: l(success, other.success),
      successContainer: l(successContainer, other.successContainer),
      onSuccessContainer: l(onSuccessContainer, other.onSuccessContainer),
      warning: l(warning, other.warning),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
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
  static const double smValue = 8,
      mdValue = 12,
      lgValue = 16,
      xlValue = 24,
      xxlValue = 32,
      fullValue = 9999;
  static const sm = BorderRadius.all(Radius.circular(smValue));
  static const md = BorderRadius.all(Radius.circular(mdValue));
  static const lg = BorderRadius.all(Radius.circular(lgValue));
  static const xl = BorderRadius.all(Radius.circular(xlValue));
  static const xxl = BorderRadius.all(Radius.circular(xxlValue));
  static const full = BorderRadius.all(Radius.circular(fullValue));
}

abstract final class AppShadow {
  // Subtle navy-tinted ambient shadow from Stitch design system
  static const s1 = [
    BoxShadow(color: Color(0x0F172B4D), blurRadius: 16, offset: Offset(0, 4)),
  ];
  static const s2 = [
    BoxShadow(color: Color(0x1F172B4D), blurRadius: 32, offset: Offset(0, 12)),
  ];
}

abstract final class AppMotion {
  static const ease = Cubic(0.2, 0, 0, 1);
  static const stateChange = Duration(milliseconds: 120);
  static const fast = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 240);
  static const slow = Duration(milliseconds: 400);
}

abstract final class AppType {
  static const tabular = [FontFeature.tabularFigures()];

  static TextStyle mono(BuildContext context, {Color? color}) {
    final c = context.colors;
    return TextStyle(
      fontFamily: 'monospace',
      fontSize: 14,
      height: 20 / 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.5,
      fontFeatures: tabular,
      color: color ?? c.onPrimaryContainer,
    );
  }
}

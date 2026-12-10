import 'package:flutter/material.dart';
import 'tokens.dart';

abstract final class AppTheme {
  static final light = _build(AppColors.light, Brightness.light);
  static final dark = _build(AppColors.dark, Brightness.dark);

  static const String _family = 'Inter';
  static const String _headlineFamily = 'Manrope';

  static TextTheme _text(AppColors c) {
    TextStyle s(double size, double lh, FontWeight w, [String family = _family]) =>
        TextStyle(
          fontFamily: family,
          fontSize: size,
          height: lh / size,
          fontWeight: w,
          letterSpacing: 0,
          color: c.text1,
        );
    return TextTheme(
      displaySmall: s(32, 40, FontWeight.w500, _headlineFamily),
      headlineSmall: s(24, 32, FontWeight.w500, _headlineFamily),
      titleLarge: s(20, 28, FontWeight.w500, _headlineFamily),
      titleMedium: s(18, 24, FontWeight.w500),
      titleSmall: s(15, 20, FontWeight.w500),
      bodyLarge: s(16, 24, FontWeight.w400),
      bodyMedium: s(14, 20, FontWeight.w400),
      bodySmall: s(12, 16, FontWeight.w400),
      labelLarge: s(15, 20, FontWeight.w500),
      labelMedium: s(13, 16, FontWeight.w500),
      labelSmall: s(12, 16, FontWeight.w500),
    );
  }

  static ThemeData _build(AppColors c, Brightness b) {
    final text = _text(c);
    final scheme = ColorScheme(
      brightness: b,
      primary: c.brand,
      onPrimary: c.onBrand,
      primaryContainer: c.surface2,
      onPrimaryContainer: c.text1,
      secondary: c.brand,
      onSecondary: c.onBrand,
      secondaryContainer: c.selected,
      onSecondaryContainer: c.text1,
      tertiary: c.brand,
      onTertiary: c.onBrand,
      tertiaryContainer: c.surface2,
      onTertiaryContainer: c.text1,
      error: c.danger,
      onError: c.bg,
      errorContainer: c.surface1,
      onErrorContainer: c.danger,
      surface: c.bg,
      onSurface: c.text1,
      onSurfaceVariant: c.text2,
      surfaceDim: c.bg,
      surfaceBright: c.surface1,
      surfaceContainerLowest: c.bg,
      surfaceContainerLow: c.surface1,
      surfaceContainer: c.surface1,
      surfaceContainerHigh: c.surface2,
      surfaceContainerHighest: c.surface3,
      outline: c.borderControl,
      outlineVariant: c.borderSubtle,
      shadow: Colors.black,
      scrim: c.scrim,
      inverseSurface: c.text1,
      onInverseSurface: c.bg,
      inversePrimary: c.brand,
      surfaceTint: Colors.transparent,
    );
    final controlShape = RoundedRectangleBorder(borderRadius: Radii.md);
    OutlineInputBorder field(Color color, [double w = 1]) =>
        OutlineInputBorder(
          borderRadius: Radii.md,
          borderSide: BorderSide(color: color, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [c],
      textTheme: text,
      fontFamily: _family,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      splashColor: c.overlay,
      highlightColor: Colors.transparent,
      hoverColor: c.overlay,
      focusColor: c.overlay,
      dividerTheme:
          DividerThemeData(color: c.borderSubtle, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.bg,
        foregroundColor: c.text1,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: c.surface1,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.lg,
          side: BorderSide(color: c.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface1,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        constraints: const BoxConstraints(minHeight: 48),
        hintStyle: text.bodyLarge?.copyWith(color: c.text3),
        labelStyle: text.bodyLarge?.copyWith(color: c.text2),
        floatingLabelStyle: text.bodyMedium?.copyWith(color: c.text2),
        helperStyle: text.bodySmall?.copyWith(color: c.text2),
        errorStyle: text.bodySmall?.copyWith(color: c.danger),
        border: field(c.borderControl),
        enabledBorder: field(c.borderControl),
        focusedBorder: field(c.brand, 1.5),
        errorBorder: field(c.danger),
        focusedErrorBorder: field(c.danger, 1.5),
        disabledBorder: field(c.borderSubtle),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: c.onBrand,
          disabledBackgroundColor: c.surface3,
          disabledForegroundColor: c.text3,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: Space.s20),
          shape: controlShape,
          textStyle: text.labelLarge,
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text1,
          side: BorderSide(color: c.borderStrong),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: Space.s20),
          shape: controlShape,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.text1,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: Space.s16),
          shape: controlShape,
          textStyle: text.labelLarge,
        ),
      ),
      iconTheme: IconThemeData(color: c.text2, size: 24),
      listTileTheme: ListTileThemeData(
        iconColor: c.text2,
        textColor: c.text1,
        selectedColor: c.text1,
        selectedTileColor: c.selected,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.s16),
        minVerticalPadding: Space.s12,
        shape: controlShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: c.selected,
        labelTextStyle:
            WidgetStatePropertyAll(text.labelSmall?.copyWith(color: c.text2)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.brand,
        linearTrackColor: c.borderSubtle,
        linearMinHeight: 4,
      ),
    );
  }
}

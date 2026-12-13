import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class AppTheme {
  /// Pointer cursor on hover for enabled buttons; default cursor when disabled.
  static final _pointerCursor = WidgetStateProperty.resolveWith<MouseCursor>(
    (states) => states.contains(WidgetState.disabled)
        ? SystemMouseCursors.basic
        : SystemMouseCursors.click,
  );

  static final light = _build(AppColors.light, Brightness.light);
  static final dark = _build(AppColors.dark, Brightness.dark);
  static final highContrastLight = _build(
    AppColors.highContrastLight,
    Brightness.light,
  );
  static final highContrastDark = _build(
    AppColors.highContrastDark,
    Brightness.dark,
  );

  /// Applies global accessibility overrides such as 56dp touch targets and
  /// instant transitions when reduced motion is enabled.
  static ThemeData withAccessibility(
    ThemeData base, {
    required bool largeTouchTargets,
    required bool reduceAnimations,
  }) {
    if (!largeTouchTargets && !reduceAnimations) return base;

    final minButton = largeTouchTargets ? const Size(56, 56) : null;
    final iconStyle = largeTouchTargets
        ? IconButton.styleFrom(minimumSize: const Size(56, 56))
              .copyWith(mouseCursor: _pointerCursor)
        : base.iconButtonTheme.style;

    return base.copyWith(
      filledButtonTheme: largeTouchTargets
          ? FilledButtonThemeData(
              style: base.filledButtonTheme.style?.copyWith(
                minimumSize: WidgetStatePropertyAll(minButton),
              ),
            )
          : base.filledButtonTheme,
      outlinedButtonTheme: largeTouchTargets
          ? OutlinedButtonThemeData(
              style: base.outlinedButtonTheme.style?.copyWith(
                minimumSize: WidgetStatePropertyAll(minButton),
              ),
            )
          : base.outlinedButtonTheme,
      textButtonTheme: largeTouchTargets
          ? TextButtonThemeData(
              style: base.textButtonTheme.style?.copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(56, 56)),
              ),
            )
          : base.textButtonTheme,
      iconButtonTheme: IconButtonThemeData(style: iconStyle),
      pageTransitionsTheme: reduceAnimations
          ? const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.iOS: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.windows: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.linux: _NoAnimationPageTransitionsBuilder(),
                TargetPlatform.macOS: _NoAnimationPageTransitionsBuilder(),
              },
            )
          : base.pageTransitionsTheme,
    );
  }

  static const String _family = 'Inter';

  static TextTheme _text(AppColors c) {
    TextStyle s(
      double size,
      double lh,
      FontWeight w, {
      double letterSpacing = 0,
    }) => TextStyle(
      fontFamily: _family,
      fontSize: size,
      height: lh / size,
      fontWeight: w,
      letterSpacing: letterSpacing,
      color: c.text1,
    );
    return TextTheme(
      displayLarge: s(36, 44, FontWeight.w700, letterSpacing: -0.5),
      displaySmall: s(28, 36, FontWeight.w700, letterSpacing: -0.25),
      headlineSmall: s(24, 32, FontWeight.w700, letterSpacing: -0.25),
      titleLarge: s(20, 28, FontWeight.w600, letterSpacing: -0.15),
      titleMedium: s(18, 24, FontWeight.w600),
      titleSmall: s(16, 22, FontWeight.w600),
      bodyLarge: s(16, 24, FontWeight.w400),
      bodyMedium: s(14, 21, FontWeight.w400),
      bodySmall: s(12, 16, FontWeight.w400),
      labelLarge: s(14, 20, FontWeight.w600, letterSpacing: 0.1),
      labelMedium: s(12, 16, FontWeight.w600, letterSpacing: 0.2),
      labelSmall: s(12, 16, FontWeight.w500, letterSpacing: 0.2),
    );
  }

  static ThemeData _build(AppColors c, Brightness b) {
    final text = _text(c);
    final scheme = ColorScheme(
      brightness: b,
      primary: c.brand,
      onPrimary: c.onBrand,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.onPrimaryContainer,
      secondary: c.secondary,
      onSecondary: c.onSecondary,
      secondaryContainer: c.secondaryContainer,
      onSecondaryContainer: c.onSecondaryContainer,
      tertiary: c.brandCyan,
      onTertiary: c.onBrand,
      tertiaryContainer: c.surface2,
      onTertiaryContainer: c.text1,
      error: c.danger,
      onError: c.onBrand,
      errorContainer: c.errorContainer,
      onErrorContainer: c.onErrorContainer,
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
      shadow: const Color(0xFF172B4D),
      scrim: c.scrim,
      inverseSurface: c.text1,
      onInverseSurface: c.bg,
      inversePrimary: c.brand,
      surfaceTint: Colors.transparent,
    );
    final controlShape = RoundedRectangleBorder(borderRadius: Radii.md);
    OutlineInputBorder field(Color color, [double w = 1]) => OutlineInputBorder(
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
      dividerTheme: DividerThemeData(
        color: c.borderSubtle,
        thickness: 1,
        space: 1,
      ),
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
        hintStyle: text.bodyMedium?.copyWith(color: c.text3),
        labelStyle: text.labelLarge?.copyWith(color: c.text1),
        floatingLabelStyle: text.labelMedium?.copyWith(color: c.brand),
        helperStyle: text.bodySmall?.copyWith(color: c.text2),
        errorStyle: text.bodySmall?.copyWith(color: c.danger),
        border: field(c.borderSubtle),
        enabledBorder: field(c.borderSubtle),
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
        ).copyWith(mouseCursor: _pointerCursor),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.text1,
          backgroundColor: c.surface1,
          side: BorderSide(color: c.borderSubtle),
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: Space.s20),
          shape: controlShape,
          textStyle: text.labelLarge,
        ).copyWith(mouseCursor: _pointerCursor),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.brand,
          minimumSize: const Size(48, 44),
          padding: const EdgeInsets.symmetric(horizontal: Space.s12),
          shape: controlShape,
          textStyle: text.labelLarge,
        ).copyWith(mouseCursor: _pointerCursor),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom().copyWith(mouseCursor: _pointerCursor),
      ),
      iconTheme: IconThemeData(color: c.text2, size: 22),
      listTileTheme: ListTileThemeData(
        iconColor: c.text2,
        textColor: c.text1,
        selectedColor: c.onPrimaryContainer,
        selectedTileColor: c.primaryContainer,
        contentPadding: const EdgeInsets.symmetric(horizontal: Space.s16),
        minVerticalPadding: Space.s12,
        shape: controlShape,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 68,
        indicatorColor: c.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(color: active ? c.brand : c.text3, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return (active ? text.labelMedium : text.labelSmall)?.copyWith(
            color: active ? c.brand : c.text3,
          );
        }),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.brand,
        linearTrackColor: c.borderSubtle,
        linearMinHeight: 4,
      ),
    );
  }
}

class _NoAnimationPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoAnimationPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/stitch_widgets.dart';
import 'package:mediconnect_mobile/design/theme.dart';

void main() {
  testWidgets('theme toggle flips the visible theme in one tap', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final cubit = AppSettingsCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
          builder: (context, settings) => MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: settings.themeMode,
            home: Scaffold(
              appBar: AppBar(actions: const [MediConnectThemeToggle()]),
            ),
          ),
        ),
      ),
    );

    // Saved preference is still "system" and the device is dark.
    expect(cubit.state.themeMode, ThemeMode.system);
    expect(
      Theme.of(tester.element(find.byType(MediConnectThemeToggle))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.byType(MediConnectThemeToggle));
    await tester.pumpAndSettle();

    expect(cubit.state.themeMode, ThemeMode.light);
    expect(
      Theme.of(tester.element(find.byType(MediConnectThemeToggle))).brightness,
      Brightness.light,
    );

    await tester.tap(find.byType(MediConnectThemeToggle));
    await tester.pumpAndSettle();

    expect(cubit.state.themeMode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.byType(MediConnectThemeToggle))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('theme toggle keeps a 44px tap target with a smaller circle', (
    tester,
  ) async {
    final cubit = AppSettingsCubit();
    addTearDown(cubit.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            appBar: AppBar(actions: const [MediConnectThemeToggle()]),
          ),
        ),
      ),
    );

    final toggle = find.byType(MediConnectThemeToggle);
    expect(tester.getSize(toggle), const Size(44, 44));

    final icon = tester.widget<Icon>(
      find.descendant(of: toggle, matching: find.byType(Icon)),
    );
    expect(icon.size, 18);
  });
}

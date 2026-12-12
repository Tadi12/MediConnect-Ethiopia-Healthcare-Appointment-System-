import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessibility_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/accessible_patient_experience_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/high_contrast_settings_screen.dart';
import 'package:mediconnect_mobile/features/auth/presentation/voice_assistance_screen.dart';

void main() {
  test('AppSettingsCubit updates and resets accessibility settings', () {
    final cubit = AppSettingsCubit();

    cubit.toggleLanguage();
    cubit.toggleCalendar();
    cubit.toggleThemeMode();
    cubit.setTextScale(1.4);
    cubit.setContrastMode(ContrastMode.highContrastDark);
    cubit.setLargeTouchTargets(true);
    cubit.setReduceAnimations(true);
    cubit.setVoiceAssistance(true);
    cubit.setSpokenNotifications(true);
    cubit.setVoiceLanguage(AppLanguage.am);

    expect(cubit.state.textScale, 1.4);
    expect(cubit.state.contrastMode, ContrastMode.highContrastDark);
    expect(cubit.state.largeTouchTargets, isTrue);
    expect(cubit.state.reduceAnimations, isTrue);
    expect(cubit.state.voiceAssistance, isTrue);
    expect(cubit.state.spokenNotifications, isTrue);
    expect(cubit.state.voiceLanguage, AppLanguage.am);

    cubit.resetAccessibilitySettings();

    expect(cubit.state.textScale, 1.0);
    expect(cubit.state.contrastMode, ContrastMode.standard);
    expect(cubit.state.largeTouchTargets, isFalse);
    expect(cubit.state.reduceAnimations, isFalse);
    expect(cubit.state.voiceAssistance, isFalse);
    expect(cubit.state.spokenNotifications, isFalse);
    expect(cubit.state.voiceLanguage, AppLanguage.en);

    // Locale and base theme preferences remain intact.
    expect(cubit.state.language, AppLanguage.am);
    expect(cubit.state.calendar, CalendarPreference.ec);
    expect(cubit.state.themeMode, ThemeMode.dark);
  });

  testWidgets(
    'AccessibilitySettingsScreen wires switches and text size to AppSettingsCubit',
    (WidgetTester tester) async {
      final cubit = AppSettingsCubit();

      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
            builder: (context, settings) => MaterialApp(
              theme: AppTheme.withAccessibility(
                AppTheme.light,
                largeTouchTargets: settings.largeTouchTargets,
                reduceAnimations: settings.reduceAnimations,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(settings.textScale),
                  disableAnimations: settings.reduceAnimations,
                ),
                child: child!,
              ),
              home: const AccessibilitySettingsScreen(),
            ),
          ),
        ),
      );

      expect(find.text('Accessibility Settings'), findsOneWidget);
      expect(find.text('Current: Normal (100%)'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Large touch targets'), 200);
      await tester.ensureVisible(find.bySemanticsLabel('Large touch targets'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Large touch targets'));
      await tester.pumpAndSettle();
      expect(cubit.state.largeTouchTargets, isTrue);

      await tester.scrollUntilVisible(find.text('Reduce animations'), 200);
      await tester.ensureVisible(find.bySemanticsLabel('Reduce animations'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Reduce animations'));
      await tester.pumpAndSettle();
      expect(cubit.state.reduceAnimations, isTrue);

      // Navigate to Text Size Settings and apply Extra-Large (140%).
      await tester.scrollUntilVisible(find.text('Text size'), -200);
      await tester.ensureVisible(find.text('Text size'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Text size'));
      await tester.pumpAndSettle();

      expect(find.text('Text Size Settings'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Extra-Large'), 200);
      await tester.ensureVisible(find.text('Extra-Large'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extra-Large'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply text size'));
      await tester.pumpAndSettle();

      expect(cubit.state.textScale, 1.4);
      expect(find.text('Current: Extra-Large (140%)'), findsOneWidget);

      // Reset restores all accessibility settings including text scale.
      await tester.scrollUntilVisible(
        find.text('Reset accessibility settings'),
        300,
      );
      await tester.ensureVisible(find.text('Reset accessibility settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset accessibility settings'));
      await tester.pumpAndSettle();

      expect(cubit.state.textScale, 1.0);
      expect(cubit.state.largeTouchTargets, isFalse);
      expect(cubit.state.reduceAnimations, isFalse);

      await tester.scrollUntilVisible(find.text('Text size'), -300);
      await tester.ensureVisible(find.text('Text size'));
      await tester.pumpAndSettle();
      expect(find.text('Current: Normal (100%)'), findsOneWidget);
    },
  );

  testWidgets('HighContrastSettingsScreen applies the selected appearance', (
    WidgetTester tester,
  ) async {
    final cubit = AppSettingsCubit();

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const HighContrastSettingsScreen(),
        ),
      ),
    );

    expect(find.text('High Contrast Mode'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);

    await tester.tap(find.text('High contrast dark'));
    await tester.pumpAndSettle();
    expect(cubit.state.contrastMode, ContrastMode.highContrastDark);

    await tester.tap(find.text('High contrast light'));
    await tester.pumpAndSettle();
    expect(cubit.state.contrastMode, ContrastMode.highContrastLight);

    await tester.tap(find.text('Standard appearance'));
    await tester.pumpAndSettle();
    expect(cubit.state.contrastMode, ContrastMode.standard);
  });

  testWidgets('VoiceAssistanceScreen runs the listening states end to end', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final cubit = AppSettingsCubit();

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const VoiceAssistanceScreen(),
        ),
      ),
    );

    expect(find.text('Voice Assistance'), findsOneWidget);
    expect(find.text('Ready to listen'), findsOneWidget);

    // The microphone refuses to start until voice assistance is enabled.
    await tester.tap(find.bySemanticsLabel('Start a voice command'));
    await tester.pump();
    expect(
      find.text('Turn on voice assistance to use the microphone.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Enable voice assistance'));
    await tester.pumpAndSettle();
    expect(cubit.state.voiceAssistance, isTrue);

    await tester.tap(find.bySemanticsLabel('Start a voice command'));
    await tester.pump();
    expect(
      find.text(
        'Speak clearly in English or Amharic. Tap the microphone again to stop.',
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Processing voice command'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Command completed'), findsOneWidget);

    // Language and feature switches persist through the settings cubit.
    await tester.scrollUntilVisible(
      find.text('አማርኛ'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('አማርኛ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('አማርኛ'));
    await tester.pumpAndSettle();
    expect(cubit.state.voiceLanguage, AppLanguage.am);

    await tester.scrollUntilVisible(
      find.text('No mic'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('No mic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No mic'));
    await tester.pumpAndSettle();
    expect(find.text('Microphone unavailable'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Voice search'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Voice search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice search'));
    await tester.pumpAndSettle();
    expect(cubit.state.voiceSearch, isFalse);
  });

  testWidgets('AccessiblePatientExperienceScreen enables accessible mode', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final cubit = AppSettingsCubit();

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const AccessiblePatientExperienceScreen(),
        ),
      ),
    );

    expect(find.text('Accessible Patient Experience'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('TalkBack and VoiceOver'), 300);
    expect(find.text('TalkBack and VoiceOver'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Confirmed'), 300);
    expect(find.text('Confirmed'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Enable accessible mode app-wide'),
      300,
    );
    await tester.ensureVisible(find.text('Enable accessible mode app-wide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enable accessible mode app-wide'));
    await tester.pumpAndSettle();

    expect(cubit.state.largeTouchTargets, isTrue);
    expect(cubit.state.reduceAnimations, isTrue);
    expect(cubit.state.contrastMode, ContrastMode.highContrastLight);
    expect(find.text('Accessible mode is on'), findsOneWidget);
  });
}

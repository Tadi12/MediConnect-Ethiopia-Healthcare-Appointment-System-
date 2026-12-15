import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import 'accessibility_settings_screen.dart';

/// Centralized preferences hub reached from every role's Profile page.
///
/// Holds the existing Calendar and Language toggles and opens the existing
/// [AccessibilitySettingsScreen]; preferences stay in [AppSettingsCubit], so
/// choices persist exactly as they did when these lived on the Profile page.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final cubit = context.read<AppSettingsCubit>();
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back to Profile',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, size: 20),
        ),
        title: const Text('Settings'),
        actions: const [MediConnectThemeToggle()],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            Space.s32,
          ),
          children: [
            StitchCard(
              padding: const EdgeInsets.symmetric(vertical: Space.s4),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: Text(s.calendarLabel),
                    subtitle: const Text('Gregorian or Ge\'ez calendar'),
                    trailing: Text(
                      settings.calendar == CalendarPreference.gc
                          ? 'Gregorian'
                          : "Ge'ez",
                      style: t.labelMedium?.copyWith(color: c.brand),
                    ),
                    onTap: cubit.toggleCalendar,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.translate_outlined),
                    title: Text(s.languageLabel),
                    subtitle: const Text('Applied throughout the app'),
                    trailing: DropdownButton<AppLanguage>(
                        isDense: true,
                        value: cubit.state.language,
                        items: [
                          DropdownMenuItem(
                            value: AppLanguage.en,
                            child: Text(
                              'EN',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          DropdownMenuItem(
                            value: AppLanguage.am,
                            child: Text(
                              'አማ',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          DropdownMenuItem(
                            value: AppLanguage.om,
                            child: Text(
                              'ኦሮ',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                          DropdownMenuItem(
                            value: AppLanguage.ti,
                            child: Text(
                              'ትግ',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            cubit.setLanguage(value);
                          }
                        },
                      ),
                    onTap: cubit.toggleLanguage,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.accessibility_new_outlined),
                    title: const Text('Accessibility'),
                    subtitle: const Text('Text, contrast, and voice options'),
                    trailing: const Icon(Icons.chevron_right_outlined),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccessibilitySettingsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

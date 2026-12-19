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
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.t('Settings'),
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: s.t('Back'),
          ),
          bodyBackgroundColor: c.surface1,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s16,
                  Space.s20,
                  Space.s16,
                  Space.s32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StitchCard(
                      padding: const EdgeInsets.symmetric(vertical: Space.s4),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.event_outlined),
                            title: Text(s.calendarLabel),
                            subtitle: Text(
                              s.pick(
                                en: "Gregorian or Ge'ez calendar",
                                am: 'ግሪጎሪያን ወይም የኢትዮጵያ ቀን አቆጣጠር',
                                om: 'Kalandarii Girigooriyaanii ykn Itoophiyaa',
                                ti: 'ግሪጎሪያን ወይ ግእዝ ዓውደ ኣዋርሕ',
                              ),
                            ),
                            trailing: Text(
                              settings.calendar == CalendarPreference.gc
                                  ? s.pick(
                                      en: 'Gregorian',
                                      am: 'ግሪጎሪያን',
                                      om: 'Girigooriyaanii',
                                      ti: 'ግሪጎሪያን',
                                    )
                                  : s.pick(
                                      en: "Ge'ez",
                                      am: 'ግዕዝ',
                                      om: 'Gi’iizii',
                                      ti: 'ግእዝ',
                                    ),
                              style: t.labelMedium?.copyWith(color: c.brand),
                            ),
                            onTap: cubit.toggleCalendar,
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.translate_outlined),
                            title: Text(s.languageLabel),
                            subtitle: Text(
                              s.pick(
                                en: 'Applied throughout the app',
                                am: 'በመላው መተግበሪያው ላይ ይተገበራል',
                                om: 'Appii guutuu irratti hojiirra oola',
                                ti: 'ኣብ መላእ መተግበሪ ይትግበር',
                              ),
                            ),
                            onTap: cubit.toggleLanguage,
                          ),
                          RadioGroup<AppLanguage>(
                            groupValue: settings.language,
                            onChanged: (value) {
                              if (value != null) {
                                cubit.setLanguage(value);
                              }
                            },
                            child: Column(
                              children: [
                                for (final (lang, label) in const [
                                  (AppLanguage.en, 'English'),
                                  (AppLanguage.am, 'አማርኛ'),
                                  (AppLanguage.om, 'Afaan Oromoo'),
                                  (AppLanguage.ti, 'ትግርኛ'),
                                ])
                                  RadioListTile<AppLanguage>(
                                    value: lang,
                                    title: Text(label, style: t.bodyMedium),
                                    dense: true,
                                    activeColor: c.brand,
                                    controlAffinity:
                                        ListTileControlAffinity.trailing,
                                  ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.brightness_6_outlined),
                            title: Text(s.t('Theme')),
                            subtitle: Text(
                              s.pick(
                                en: 'Follow device theme or choose light/dark',
                                am: 'የመሣሪያውን ገጽታ ይከተሉ ወይም ብርሃን/ጨለማ ይምረጡ',
                                om: 'Bifa bilbilaa hordofaa ykn ifa/dukkana filadhaa',
                                ti: 'መልክዕ መሳርሒ ተኸተሉ ወይ ብርሃን/ጸልማት ምረጹ',
                              ),
                            ),
                          ),
                          RadioGroup<ThemeMode>(
                            groupValue: settings.themeMode,
                            onChanged: (value) {
                              if (value != null) {
                                if (settings.contrastMode !=
                                    ContrastMode.standard) {
                                  cubit.setContrastMode(ContrastMode.standard);
                                }
                                cubit.setThemeMode(value);
                              }
                            },
                            child: Column(
                              children: [
                                for (final (mode, label) in [
                                  (ThemeMode.system, s.t('System default')),
                                  (ThemeMode.light, s.t('Light')),
                                  (ThemeMode.dark, s.t('Dark')),
                                ])
                                  RadioListTile<ThemeMode>(
                                    value: mode,
                                    title: Text(label, style: t.bodyMedium),
                                    dense: true,
                                    activeColor: c.brand,
                                    controlAffinity:
                                        ListTileControlAffinity.trailing,
                                  ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              Icons.accessibility_new_outlined,
                            ),
                            title: Text(s.t('Accessibility')),
                            subtitle: Text(
                              s.pick(
                                en: 'Text, contrast, and voice options',
                                am: 'የጽሑፍ፣ ንፅፅር እና የድምጽ አማራጮች',
                                om: 'Filannoowwan barruu, garaagarummaa ifaa fi sagalee',
                                ti: 'ኣማራጽታት ጽሑፍ፣ ንጽጽርን ድምጽን',
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_outlined),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const AccessibilitySettingsScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

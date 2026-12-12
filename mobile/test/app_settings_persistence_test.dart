import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/storage/app_settings_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemorySettingsStorage implements AppSettingsStorage {
  AppSettingsState? stored;
  final List<AppSettingsState> saves = [];

  @override
  Future<AppSettingsState?> load() async => stored;

  @override
  Future<void> save(AppSettingsState state) async {
    stored = state;
    saves.add(state);
  }
}

const _custom = AppSettingsState(
  language: AppLanguage.am,
  calendar: CalendarPreference.ec,
  themeMode: ThemeMode.dark,
  textScale: 1.3,
  contrastMode: ContrastMode.highContrastDark,
  largeTouchTargets: true,
  reduceAnimations: true,
  voiceAssistance: true,
  spokenNotifications: true,
  voiceSearch: false,
  voiceNavigation: false,
  voiceLanguage: AppLanguage.am,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('restores persisted settings on start', () async {
    final storage = _MemorySettingsStorage()..stored = _custom;
    final cubit = AppSettingsCubit(storage: storage);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(cubit.state, _custom);
    await cubit.close();
  });

  test('empty storage keeps defaults', () async {
    final cubit = AppSettingsCubit(storage: _MemorySettingsStorage());
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(cubit.state, const AppSettingsState());
    await cubit.close();
  });

  test('every settings change is saved', () async {
    final storage = _MemorySettingsStorage();
    final cubit = AppSettingsCubit(storage: storage);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    cubit.setContrastMode(ContrastMode.highContrastLight);
    cubit.setTextScale(1.3);
    cubit.toggleLanguage();
    cubit.setLargeTouchTargets(true);
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(storage.saves, isNotEmpty);
    expect(storage.stored?.contrastMode, ContrastMode.highContrastLight);
    expect(storage.stored?.textScale, 1.3);
    expect(storage.stored?.language, AppLanguage.am);
    expect(storage.stored?.largeTouchTargets, isTrue);
    await cubit.close();
  });

  test('open when no storage is provided', () async {
    final cubit = AppSettingsCubit();
    cubit.setReduceAnimations(true);
    expect(cubit.state.reduceAnimations, isTrue);
    await cubit.close();
  });

  test('shared preferences storage round-trips every field', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = SharedPreferencesAppSettingsStorage();

    expect(await storage.load(), isNull);

    await storage.save(_custom);
    expect(await storage.load(), _custom);
  });
}

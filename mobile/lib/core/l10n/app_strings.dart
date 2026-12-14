import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AppLanguage { en, am }

enum CalendarPreference { gc, ec }

enum ContrastMode { standard, highContrastLight, highContrastDark }

/// Persistence boundary for [AppSettingsCubit].
///
/// The production implementation lives in `core/storage`; tests can pass an
/// in-memory implementation. A `null` storage keeps settings in memory only.
abstract class AppSettingsStorage {
  Future<AppSettingsState?> load();
  Future<void> save(AppSettingsState state);
}

class AppSettingsState extends Equatable {
  const AppSettingsState({
    this.language = AppLanguage.en,
    this.calendar = CalendarPreference.gc,
    this.themeMode = ThemeMode.system,
    this.textScale = 1.0,
    this.contrastMode = ContrastMode.standard,
    this.largeTouchTargets = false,
    this.reduceAnimations = false,
    this.voiceAssistance = false,
    this.spokenNotifications = false,
    this.voiceSearch = true,
    this.voiceNavigation = true,
    this.voiceLanguage = AppLanguage.en,
  });

  final AppLanguage language;
  final CalendarPreference calendar;
  final ThemeMode themeMode;
  final double textScale;
  final ContrastMode contrastMode;
  final bool largeTouchTargets;
  final bool reduceAnimations;
  final bool voiceAssistance;
  final bool spokenNotifications;
  final bool voiceSearch;
  final bool voiceNavigation;
  final AppLanguage voiceLanguage;

  AppSettingsState copyWith({
    AppLanguage? language,
    CalendarPreference? calendar,
    ThemeMode? themeMode,
    double? textScale,
    ContrastMode? contrastMode,
    bool? largeTouchTargets,
    bool? reduceAnimations,
    bool? voiceAssistance,
    bool? spokenNotifications,
    bool? voiceSearch,
    bool? voiceNavigation,
    AppLanguage? voiceLanguage,
  }) {
    return AppSettingsState(
      language: language ?? this.language,
      calendar: calendar ?? this.calendar,
      themeMode: themeMode ?? this.themeMode,
      textScale: textScale ?? this.textScale,
      contrastMode: contrastMode ?? this.contrastMode,
      largeTouchTargets: largeTouchTargets ?? this.largeTouchTargets,
      reduceAnimations: reduceAnimations ?? this.reduceAnimations,
      voiceAssistance: voiceAssistance ?? this.voiceAssistance,
      spokenNotifications: spokenNotifications ?? this.spokenNotifications,
      voiceSearch: voiceSearch ?? this.voiceSearch,
      voiceNavigation: voiceNavigation ?? this.voiceNavigation,
      voiceLanguage: voiceLanguage ?? this.voiceLanguage,
    );
  }

  @override
  List<Object?> get props => [
    language,
    calendar,
    themeMode,
    textScale,
    contrastMode,
    largeTouchTargets,
    reduceAnimations,
    voiceAssistance,
    spokenNotifications,
    voiceSearch,
    voiceNavigation,
    voiceLanguage,
  ];
}

class AppSettingsCubit extends Cubit<AppSettingsState> {
  AppSettingsCubit({this._storage}) : super(const AppSettingsState()) {
    _restore();
  }

  final AppSettingsStorage? _storage;

  Future<void> _restore() async {
    final saved = await _storage?.load();
    if (saved != null && !isClosed) emit(saved);
  }

  void _commit(AppSettingsState next) {
    emit(next);
    final storage = _storage;
    if (storage != null) unawaited(storage.save(next));
  }

  void toggleLanguage() {
    _commit(
      state.copyWith(
        language: state.language == AppLanguage.en
            ? AppLanguage.am
            : AppLanguage.en,
      ),
    );
  }

  void toggleCalendar() {
    _commit(
      state.copyWith(
        calendar: state.calendar == CalendarPreference.gc
            ? CalendarPreference.ec
            : CalendarPreference.gc,
      ),
    );
  }

  void toggleThemeMode() {
    _commit(
      state.copyWith(
        themeMode: state.themeMode == ThemeMode.dark
            ? ThemeMode.light
            : ThemeMode.dark,
      ),
    );
  }

  void setThemeMode(ThemeMode mode) => _commit(state.copyWith(themeMode: mode));

  void setTextScale(double value) => _commit(state.copyWith(textScale: value));

  void setContrastMode(ContrastMode mode) =>
      _commit(state.copyWith(contrastMode: mode));

  void setLargeTouchTargets(bool enabled) =>
      _commit(state.copyWith(largeTouchTargets: enabled));

  void setReduceAnimations(bool enabled) =>
      _commit(state.copyWith(reduceAnimations: enabled));

  void setVoiceAssistance(bool enabled) =>
      _commit(state.copyWith(voiceAssistance: enabled));

  void setSpokenNotifications(bool enabled) =>
      _commit(state.copyWith(spokenNotifications: enabled));

  void setVoiceSearch(bool enabled) =>
      _commit(state.copyWith(voiceSearch: enabled));

  void setVoiceNavigation(bool enabled) =>
      _commit(state.copyWith(voiceNavigation: enabled));

  void setVoiceLanguage(AppLanguage language) =>
      _commit(state.copyWith(voiceLanguage: language));

  /// Restores all accessibility preferences to defaults while keeping locale
  /// and base light/dark preference intact.
  void resetAccessibilitySettings() {
    _commit(
      state.copyWith(
        textScale: 1.0,
        contrastMode: ContrastMode.standard,
        largeTouchTargets: false,
        reduceAnimations: false,
        voiceAssistance: false,
        spokenNotifications: false,
        voiceSearch: true,
        voiceNavigation: true,
        voiceLanguage: AppLanguage.en,
      ),
    );
  }
}

class AppStrings {
  AppStrings(this.lang);
  final AppLanguage lang;

  bool get isAm => lang == AppLanguage.am;

  String get appTitle => isAm ? 'ሜዲኮኔክት ኢትዮጵያ' : 'MediConnect Ethiopia';
  String get signIn => isAm ? 'ግባ' : 'Sign in';
  String get signOut => isAm ? 'ውጣ' : 'Sign out';
  String get register => isAm ? 'ተመዝገብ' : 'Create account';
  String get emailOrPhoneLabel =>
      isAm ? 'ኢሜይል ወይም ስልክ ቁጥር' : 'Email or phone number';
  String get emailLabel => isAm ? 'ኢሜይል (ለመግቢያ እና ኮድ)' : 'Email address';
  String get phoneLabel => isAm
      ? 'ስልክ ቁጥር (+2519... ወይም 09...)'
      : 'Ethiopian phone (+2519... / 09...)';
  String get fullNameLabel => isAm ? 'ሙሉ ስም' : 'Full name';
  String get passwordLabel => isAm ? 'የይለፍ ቃል' : 'Password';
  String get verifyEmailTitle => isAm ? 'ኢሜይልዎን ያረጋግጡ' : 'Verify your email';
  String get otpCodeLabel => isAm ? 'ባለ 6 አሃዝ ኮድ' : '6-digit verification code';
  String get verifyButton => isAm ? 'አረጋግጥ' : 'Verify';
  String get resendOtp => isAm ? 'ኮድ ዳግም ላክ' : 'Resend code';
  String get forgotPassword => isAm ? 'የይለፍ ቃል ረሱ?' : 'Forgot password?';
  String get noAccount =>
      isAm ? 'መለያ የለዎትም? ይመዝገቡ' : 'New here? Create an account';
  String get haveAccount =>
      isAm ? 'መለያ አለዎት? ይግቡ' : 'Already have an account? Sign in';
  String get homeTab => isAm ? 'መነሻ' : 'Home';
  String get bookingsTab => isAm ? 'ቀጠሮዎች' : 'Bookings';
  String get profileTab => isAm ? 'መገለጫ' : 'Profile';
  String get calendarLabel => isAm ? 'የቀን አቆጣጠር' : 'Calendar';
  String get languageLabel => isAm ? 'ቋንቋ' : 'Language';
  String get themeLabel => isAm ? 'ገጽታ' : 'Appearance';
  String get otpSentHint => isAm
      ? 'የማረጋገጫ ኮድ በኢሜይል ተልኳል።'
      : 'Enter the 6-digit code sent to your email via Brevo.';

  // --- Patient registration ---
  String get createPatientAccountTitle =>
      isAm ? 'የታካሚ መለያ ይፍጠሩ' : 'Create Patient Account';
  String get createPatientAccountSubtitle =>
      isAm
          ? 'የተረጋገጡ ሆስፒታሎችን ለመፈለግ እና ቀጠሮዎችን ለመያዝ ይመዝገቡ።'
          : 'Register as a patient to search verified hospitals, book doctor appointments, and manage your visits.';
  String get registerAsPatientButton => isAm ? 'እንደታካሚ ይመዝገቡ' : 'Register as Patient';

  // --- Applicant (facility) registration ---
  String get createApplicantAccountTitle =>
      isAm ? 'የደቀመቛ መለያ ይፍጠሩ' : 'Create Applicant Account';
  String get createApplicantAccountSubtitle =>
      isAm
          ? 'ከዚህ መለያ የጤና ተቋሙ አይተቋምም። የጤና ተቋሙ መለያ ለመጀመሪያ ደቀመቛ መለያ ይፍጠሩ፣ ᐑይበት በመግቢያ አንድ ደቀመቛ መለያ ይፍጠሩ።'
          : 'Creating an applicant account does not register a healthcare facility. First create your applicant account, then log in to submit a facility application.';
  String get registerAsApplicantButton =>
      isAm ? 'እንደደቀመቛ ይመዝገቡ' : 'Register as Applicant';
}

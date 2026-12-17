import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AppLanguage { en, am, om, ti }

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
    this.hapticFeedback = false,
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
  final bool hapticFeedback;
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
    bool? hapticFeedback,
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
      hapticFeedback: hapticFeedback ?? this.hapticFeedback,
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
    hapticFeedback,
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
        language: switch (state.language) {
          AppLanguage.en => AppLanguage.am,
          AppLanguage.am => AppLanguage.om,
          AppLanguage.om => AppLanguage.ti,
          AppLanguage.ti => AppLanguage.en,
        },
      ),
    );
  }

  void setLanguage(AppLanguage language) =>
      _commit(state.copyWith(language: language));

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

  void setHapticFeedback(bool enabled) =>
      _commit(state.copyWith(hapticFeedback: enabled));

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
        hapticFeedback: false,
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
  bool get isOm => lang == AppLanguage.om;
  bool get isTi => lang == AppLanguage.ti;

  String get appTitle => switch (lang) {
        AppLanguage.am => 'ሜዲኮኔክት ኢትዮጵያ',
        AppLanguage.om => 'MediConnect Itoophiyaa',
        AppLanguage.ti => 'MediConnect ኢትዮጵያ',
        _ => 'MediConnect Ethiopia',
      };
  String get signIn => switch (lang) {
        AppLanguage.am => 'ግባ',
        AppLanguage.om => 'Isaan bulchi',
        AppLanguage.ti => 'ግብረሳ',
        _ => 'Sign in',
      };
  String get signOut => switch (lang) {
        AppLanguage.am => 'ውጣ',
        AppLanguage.om => 'Bulchi',
        AppLanguage.ti => 'ውግነት',
        _ => 'Sign out',
      };
  String get register => switch (lang) {
        AppLanguage.am => 'ተመዝገብ',
        AppLanguage.om => 'Barruudha',
        AppLanguage.ti => 'ምክንያት',
        _ => 'Create account',
      };
  String get emailOrPhoneLabel => switch (lang) {
        AppLanguage.am => 'ኢሜይል ወይም ስልክ ቁጥር',
        AppLanguage.om => 'Imeelioo fi baalkee qoodaa',
        AppLanguage.ti => 'ኢሜይል ወይም ስልክ ቁጥር',
        _ => 'Email or phone number',
      };
  String get emailLabel => switch (lang) {
        AppLanguage.am => 'ኢሜይል (ለመግቢያ እና ኮድ)',
        AppLanguage.om => 'Imeelioo (barbaachisaa fi kodii)',
        AppLanguage.ti => 'ኢሜይል (ለመግቢያ እና ኮድ)',
        _ => 'Email address',
      };
  String get phoneLabel => switch (lang) {
        AppLanguage.am => 'ስልክ',
        AppLanguage.om => 'Baalkee',
        AppLanguage.ti => 'ስልክ',
        _ => 'Phone',
      };
  String get fullNameLabel => switch (lang) {
        AppLanguage.am => 'ሙሉ ስም',
        AppLanguage.om => 'Magala guutu',
        AppLanguage.ti => 'ስም ንገረም',
        _ => 'Full name',
      };
  String get passwordLabel => switch (lang) {
        AppLanguage.am => 'የይለፍ ቃል',
        AppLanguage.om => 'Bulluu kan akka jiran',
        AppLanguage.ti => 'የይለፍ ቃል',
        _ => 'Password',
      };
  String get verifyEmailTitle => switch (lang) {
        AppLanguage.am => 'ኢሜይልዎን ያረጋግጡ',
        AppLanguage.om => 'Imeelioota tiksu',
        AppLanguage.ti => 'ኢሜይልኩን ይረግጥ',
        _ => 'Verify your email',
      };
  String get otpCodeLabel => switch (lang) {
        AppLanguage.am => 'ባለ 6 አሃዝ ኮድ',
        AppLanguage.om => 'Kodii 6 qoodaan',
        AppLanguage.ti => 'ባለ 6 አሃዝ ኮድ',
        _ => '6-digit verification code',
      };
  String get verifyButton => switch (lang) {
        AppLanguage.am => 'አረጋግጥ',
        AppLanguage.om => 'Jalladha',
        AppLanguage.ti => 'ይረግጥ',
        _ => 'Verify',
      };
  String get resendOtp => switch (lang) {
        AppLanguage.am => 'ኮድ ዳግም ላክ',
        AppLanguage.om => 'Kodii hawwii nagaan',
        AppLanguage.ti => 'ኮድ ምላሽ',
        _ => 'Resend code',
      };
  String get forgotPassword => switch (lang) {
        AppLanguage.am => 'የይለፍ ቃል ረሱ?',
        AppLanguage.om => 'Bulluu kan akka jiran amma?',
        AppLanguage.ti => 'የይለፍ ቃል አልፈጽም?',
        _ => 'Forgot password?',
      };
  String get noAccount => switch (lang) {
        AppLanguage.am => 'መለያ የለዎትም? ይመዝገቡ',
        AppLanguage.om => 'Hirmaa duuti? Barruu',
        AppLanguage.ti => 'መለያ የለን? ይመዝገቡ',
        _ => 'New here? Create an account',
      };
  String get haveAccount => switch (lang) {
        AppLanguage.am => 'መለያ አለዎት? ይግቡ',
        AppLanguage.om => 'Hirmaa jiran? Bulchi',
        AppLanguage.ti => 'መለያ አለብዎ? ይግቡ',
        _ => 'Already have an account? Sign in',
      };
  String get homeTab => switch (lang) {
        AppLanguage.am => 'መነሻ',
        AppLanguage.om => 'Maali',
        AppLanguage.ti => 'መንገድ',
        _ => 'Home',
      };
  String get bookingsTab => switch (lang) {
        AppLanguage.am => 'ቀጠሮዎች',
        AppLanguage.om => 'Balbaan ajajamutiin',
        AppLanguage.ti => 'ቀጥሮች',
        _ => 'Bookings',
      };
  String get profileTab => switch (lang) {
        AppLanguage.am => 'መገለጫ',
        AppLanguage.om => 'Fiila',
        AppLanguage.ti => 'መሪ',
        _ => 'Profile',
      };
  String get calendarLabel => switch (lang) {
        AppLanguage.am => 'የቀን አቆጣጠር',
        AppLanguage.om => 'Baalli',
        AppLanguage.ti => 'የስአት ትንበታ',
        _ => 'Calendar',
      };
  String get languageLabel => switch (lang) {
        AppLanguage.am => 'ቋንቋ',
        AppLanguage.om => 'Afaan',
        AppLanguage.ti => 'ቋንቋ',
        _ => 'Language',
      };
  String get themeLabel => switch (lang) {
        AppLanguage.am => 'ገጽታ',
        AppLanguage.om => 'Gabaabi',
        AppLanguage.ti => 'እንቁላል',
        _ => 'Appearance',
      };
  String get otpSentHint => switch (lang) {
        AppLanguage.am => 'የማረጋገጫ ኮድ በኢሜይል ተልኳል።',
        AppLanguage.om => 'Kodii barbaachisii meemeela barruu.',
        AppLanguage.ti => 'ባለ 6 አሃዝ ኮድ በኢሜይል ተልከለ።',
        _ => 'Enter the 6-digit code sent to your email via Brevo.',
      };

  // --- Patient registration ---
  String get createPatientAccountTitle => switch (lang) {
        AppLanguage.am => 'የታካሚ መለያ ይፍጠሩ',
        AppLanguage.om => 'Badaa magaalaa barruudha',
        AppLanguage.ti => 'የግብረሳዊ መለያ ይፍጠሩ',
        _ => 'Create Patient Account',
      };
  String get createPatientAccountSubtitle => switch (lang) {
        AppLanguage.am => 'የተረጋገጡ ሆስፒታሎችን ለመፈለግ እና ቀጠሮዎችን ለመያዝ ይመዝገቡ።',
        AppLanguage.om => 'Bosonaa tureefaman deebii fi balbaanii doktaraanii hin jiruuf, qabqabee.',
        AppLanguage.ti => 'የተረጉገቡ መንከቶችን ለመፈለግ እና ስራዎችን ለመያዝ ይመዝገቡ።',
        _ => 'Register as a patient to search verified hospitals, book doctor appointments, and manage your visits.',
      };
  String get registerAsPatientButton => switch (lang) {
        AppLanguage.am => 'እንደታካሚ ይመዝገቡ',
        AppLanguage.om => 'Illaala magaalatti barruu',
        AppLanguage.ti => 'እንደግብረሳ ይመዝገቡ',
        _ => 'Register as Patient',
      };

  // --- Applicant (facility) registration ---
  String get createApplicantAccountTitle => switch (lang) {
        AppLanguage.am => 'የደቀመቛ መለያ ይፍጠሩ',
        AppLanguage.om => 'Badaa qajeelotaa barruudha',
        AppLanguage.ti => 'የመለያውን መልካም ይፍጠሩ',
        _ => 'Create Applicant Account',
      };
  String get createApplicantAccountSubtitle => switch (lang) {
        AppLanguage.am => 'ከዚህ መለያ የጤና ተቋሙ አይተቋምም። የጤና ተቋሙ መለያ ለመጀመሪያ ደቀመቛ መለያ ይፍጠሩ፣ ᐑይበት በመግቢያ አንድ ደቀመቛ መለያ ይፍጠሩ።',
        AppLanguage.om => 'Qajeeloota barruusan ni qophee, qabqabee.',
        AppLanguage.ti => 'መለያ አልተፈጥሯል። መጀመሪያ ይመዝገቡ፣ በስተቀሳቢር መግቢያ ይኽእላል።',
        _ => 'Creating an applicant account does not register a healthcare facility. First create your applicant account, then log in to submit a facility application.',
      };
  String get registerAsApplicantButton => switch (lang) {
        AppLanguage.am => 'እንደደቀመቛ ይመዝገቡ',
        AppLanguage.om => 'Illaala qajeeloota barruu',
        AppLanguage.ti => 'እንደመለያው ይመዝገቡ',
        _ => 'Register as Applicant',
      };
}

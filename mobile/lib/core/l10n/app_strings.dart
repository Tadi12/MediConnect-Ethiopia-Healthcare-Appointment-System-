import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app_translations.dart';
export 'app_translations.dart';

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

  String t(String en) => AppTranslations.t(lang, en);

  String pick({
    required String en,
    required String am,
    required String om,
    required String ti,
  }) =>
      tr4(lang, en: en, am: am, om: om, ti: ti);

  String get appTitle => switch (lang) {
        AppLanguage.am => 'ሜዲኮኔክት ኢትዮጵያ',
        AppLanguage.om => 'MediConnect Itoophiyaa',
        AppLanguage.ti => 'MediConnect ኢትዮጵያ',
        _ => 'MediConnect Ethiopia',
      };
  String get signIn => switch (lang) {
        AppLanguage.am => 'ግባ',
        AppLanguage.om => 'Seeni',
        AppLanguage.ti => 'እቶ',
        _ => 'Sign in',
      };
  String get signOut => switch (lang) {
        AppLanguage.am => 'ውጣ',
        AppLanguage.om => 'Ba’i',
        AppLanguage.ti => 'ውጻእ',
        _ => 'Sign out',
      };
  String get register => switch (lang) {
        AppLanguage.am => 'ተመዝገብ',
        AppLanguage.om => 'Galmaa’i',
        AppLanguage.ti => 'ተመዝገብ',
        _ => 'Create account',
      };
  String get emailOrPhoneLabel => switch (lang) {
        AppLanguage.am => 'ኢሜይል ወይም ስልክ ቁጥር',
        AppLanguage.om => 'Imeelii ykn lakkoofsa bilbilaa',
        AppLanguage.ti => 'ኢመይል ወይ ቁጽሪ ስልኪ',
        _ => 'Email or phone number',
      };
  String get emailLabel => switch (lang) {
        AppLanguage.am => 'ኢሜይል (ለመግቢያ እና ኮድ)',
        AppLanguage.om => 'Teessoo imeelii',
        AppLanguage.ti => 'ኣድራሻ ኢመይል',
        _ => 'Email address',
      };
  String get phoneLabel => switch (lang) {
        AppLanguage.am => 'ስልክ',
        AppLanguage.om => 'Bilbila',
        AppLanguage.ti => 'ስልኪ',
        _ => 'Phone',
      };
  String get fullNameLabel => switch (lang) {
        AppLanguage.am => 'ሙሉ ስም',
        AppLanguage.om => 'Maqaa guutuu',
        AppLanguage.ti => 'ምሉእ ስም',
        _ => 'Full name',
      };
  String get passwordLabel => switch (lang) {
        AppLanguage.am => 'የይለፍ ቃል',
        AppLanguage.om => 'Jecha iccitii',
        AppLanguage.ti => 'ቃል ምስጢር',
        _ => 'Password',
      };
  String get verifyEmailTitle => switch (lang) {
        AppLanguage.am => 'ኢሜይልዎን ያረጋግጡ',
        AppLanguage.om => 'Imeelii keessan mirkaneessaa',
        AppLanguage.ti => 'ኢመይልኩም ኣረጋግጹ',
        _ => 'Verify your email',
      };
  String get otpCodeLabel => switch (lang) {
        AppLanguage.am => 'ባለ 6 አሃዝ ኮድ',
        AppLanguage.om => 'Koodii mirkaneessaa dijiitii 6',
        AppLanguage.ti => '6-ዲጂት ናይ መረጋገጺ ኮድ',
        _ => '6-digit verification code',
      };
  String get verifyButton => switch (lang) {
        AppLanguage.am => 'አረጋግጥ',
        AppLanguage.om => 'Mirkaneessi',
        AppLanguage.ti => 'ኣረጋግጽ',
        _ => 'Verify',
      };
  String get resendOtp => switch (lang) {
        AppLanguage.am => 'ኮድ ዳግም ላክ',
        AppLanguage.om => 'Koodii irra deebi’ii ergi',
        AppLanguage.ti => 'ኮድ እንደገና ስደድ',
        _ => 'Resend code',
      };
  String get forgotPassword => switch (lang) {
        AppLanguage.am => 'የይለፍ ቃል ረሱ?',
        AppLanguage.om => 'Jecha iccitii dagattanii?',
        AppLanguage.ti => 'ቃል ምስጢር ረሲዕኩም?',
        _ => 'Forgot password?',
      };
  String get noAccount => switch (lang) {
        AppLanguage.am => 'መለያ የለዎትም? ይመዝገቡ',
        AppLanguage.om => 'Haaraa dhaa? Herrega uumi',
        AppLanguage.ti => 'ሓድሽ ዲኹም? ኣካውንት ፍጠሩ',
        _ => 'New here? Create an account',
      };
  String get haveAccount => switch (lang) {
        AppLanguage.am => 'መለያ አለዎት? ይግቡ',
        AppLanguage.om => 'Duraan herrega qabduu? Seenaa',
        AppLanguage.ti => 'ኣካውንት ኣለኩም ዶ? እተዉ',
        _ => 'Already have an account? Sign in',
      };
  String get homeTab => switch (lang) {
        AppLanguage.am => 'መነሻ',
        AppLanguage.om => 'Mana',
        AppLanguage.ti => 'መበገሲ',
        _ => 'Home',
      };
  String get bookingsTab => switch (lang) {
        AppLanguage.am => 'ቀጠሮዎች',
        AppLanguage.om => 'Beellamoota',
        AppLanguage.ti => 'ቆጸራታት',
        _ => 'Bookings',
      };
  String get profileTab => switch (lang) {
        AppLanguage.am => 'መገለጫ',
        AppLanguage.om => 'Piroofaayilii',
        AppLanguage.ti => 'መግለጺ',
        _ => 'Profile',
      };
  String get calendarLabel => switch (lang) {
        AppLanguage.am => 'የቀን አቆጣጠር',
        AppLanguage.om => 'Kalandarii',
        AppLanguage.ti => 'ዓውደ ኣዋርሕ',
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
        AppLanguage.om => 'Bifa',
        AppLanguage.ti => 'መልክዕ',
        _ => 'Appearance',
      };
  String get otpSentHint => switch (lang) {
        AppLanguage.am => 'የማረጋገጫ ኮድ በኢሜይል ተልኳል።',
        AppLanguage.om => 'Koodii dijiitii 6 gara imeelii keessanitti ergame galchaa.',
        AppLanguage.ti => 'ናብ ኢመይልኩም ዝተላእከ 6-ዲጂት ኮድ ኣእትዉ።',
        _ => 'Enter the 6-digit code sent to your email via Brevo.',
      };

  // --- Patient registration ---
  String get createPatientAccountTitle => switch (lang) {
        AppLanguage.am => 'የታካሚ መለያ ይፍጠሩ',
        AppLanguage.om => 'Herrega dhukkubsataa uumi',
        AppLanguage.ti => 'ናይ ሕሙም ኣካውንት ፍጠር',
        _ => 'Create Patient Account',
      };
  String get createPatientAccountSubtitle => switch (lang) {
        AppLanguage.am => 'የተረጋገጡ ሆስፒታሎችን ለመፈለግ እና ቀጠሮዎችን ለመያዝ ይመዝገቡ።',
        AppLanguage.om => 'Hospitaalawwan mirkanaa’an barbaaduu fi beellama qabachuuf galmaa’aa.',
        AppLanguage.ti => 'ዝተረጋገጹ ሆስፒታላት ንምድላይን ቆጸራ ንምሓዝን ተመዝገቡ።',
        _ => 'Register as a patient to search verified hospitals, book doctor appointments, and manage your visits.',
      };
  String get registerAsPatientButton => switch (lang) {
        AppLanguage.am => 'እንደታካሚ ይመዝገቡ',
        AppLanguage.om => 'Akka dhukkubsataatti galmaa’i',
        AppLanguage.ti => 'ከም ሕሙም ተመዝገብ',
        _ => 'Register as Patient',
      };

  // --- Applicant (facility) registration ---
  String get createApplicantAccountTitle => switch (lang) {
        AppLanguage.am => 'የአመልካች መለያ ይፍጠሩ',
        AppLanguage.om => 'Herrega iyyataa uumi',
        AppLanguage.ti => 'ናይ ኣመልካቲ ኣካውንት ፍጠር',
        _ => 'Create Applicant Account',
      };
  String get createApplicantAccountSubtitle => switch (lang) {
        AppLanguage.am => 'መጀመሪያ የአመልካች መለያ ይፍጠሩ፣ ከዚያ የጤና ተቋም ማመልከቻ ለማስገባት ይግቡ።',
        AppLanguage.om => 'Jalqaba herrega iyyataa uumaa, itti aansuun iyyannoo dhaabbata fayyaa galchuuf seenaa.',
        AppLanguage.ti => 'መጀመርታ ናይ ኣመልካቲ ኣካውንት ፍጠሩ፣ ድሕሪኡ መመልከቲ ትካል ጥዕና ንምእታው እተዉ።',
        _ => 'Creating an applicant account does not register a healthcare facility. First create your applicant account, then log in to submit a facility application.',
      };
  String get registerAsApplicantButton => switch (lang) {
        AppLanguage.am => 'እንደአመልካች ይመዝገቡ',
        AppLanguage.om => 'Akka iyyataatti galmaa’i',
        AppLanguage.ti => 'ከም ኣመልካቲ ተመዝገብ',
        _ => 'Register as Applicant',
      };
}

/// Returns the active [AppStrings] for [context], or English when no
/// [AppSettingsCubit] is in scope (for example isolated widget tests).
AppStrings appStringsOf(BuildContext context) {
  try {
    return AppStrings(context.watch<AppSettingsCubit>().state.language);
  } catch (_) {
    return AppStrings(AppLanguage.en);
  }
}

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum AppLanguage { en, am }

enum CalendarPreference { gc, ec }

class AppSettingsState extends Equatable {
  const AppSettingsState({
    this.language = AppLanguage.en,
    this.calendar = CalendarPreference.gc,
    this.themeMode = ThemeMode.system,
  });

  final AppLanguage language;
  final CalendarPreference calendar;
  final ThemeMode themeMode;

  AppSettingsState copyWith({
    AppLanguage? language,
    CalendarPreference? calendar,
    ThemeMode? themeMode,
  }) {
    return AppSettingsState(
      language: language ?? this.language,
      calendar: calendar ?? this.calendar,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  List<Object?> get props => [language, calendar, themeMode];
}

class AppSettingsCubit extends Cubit<AppSettingsState> {
  AppSettingsCubit() : super(const AppSettingsState());

  void toggleLanguage() {
    emit(state.copyWith(
      language:
          state.language == AppLanguage.en ? AppLanguage.am : AppLanguage.en,
    ));
  }

  void toggleCalendar() {
    emit(state.copyWith(
      calendar: state.calendar == CalendarPreference.gc
          ? CalendarPreference.ec
          : CalendarPreference.gc,
    ));
  }

  void toggleThemeMode() {
    emit(state.copyWith(
      themeMode: state.themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark,
    ));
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
  String get phoneLabel =>
      isAm ? 'ስልክ ቁጥር (+2519... ወይም 09...)' : 'Ethiopian phone (+2519... / 09...)';
  String get fullNameLabel => isAm ? 'ሙሉ ስም' : 'Full name';
  String get passwordLabel => isAm ? 'የይለፍ ቃል' : 'Password';
  String get verifyEmailTitle => isAm ? 'ኢሜይልዎን ያረጋግጡ' : 'Verify your email';
  String get otpCodeLabel => isAm ? 'ባለ 6 አሃዝ ኮድ' : '6-digit verification code';
  String get verifyButton => isAm ? 'አረጋግጥ' : 'Verify';
  String get resendOtp => isAm ? 'ኮድ ዳግም ላክ' : 'Resend code';
  String get forgotPassword => isAm ? 'የይለፍ ቃል ረሱ?' : 'Forgot password?';
  String get noAccount => isAm ? 'መለያ የለዎትም? ይመዝገቡ' : 'New here? Create an account';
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
}

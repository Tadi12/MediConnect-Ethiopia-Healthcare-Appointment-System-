import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';

/// Respects the user's `hapticFeedback` accessibility setting before
/// triggering device vibration / haptics.
class AppHaptics {
  AppHaptics._();

  static bool _isEnabled(BuildContext context) {
    try {
      return context.read<AppSettingsCubit>().state.hapticFeedback;
    } catch (_) {
      return false;
    }
  }

  static void selection(BuildContext context) {
    if (_isEnabled(context)) {
      HapticFeedback.selectionClick();
    }
  }

  static void impact(BuildContext context) {
    if (_isEnabled(context)) {
      HapticFeedback.mediumImpact();
    }
  }

  static void alert(BuildContext context) {
    if (_isEnabled(context)) {
      HapticFeedback.vibrate();
    }
  }
}

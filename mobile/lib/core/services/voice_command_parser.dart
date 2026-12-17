import 'dart:async';

enum VoiceActionType {
  openAppointments,
  openExplore,
  openNotifications,
  openProfile,
  openSettings,
  search,
}

class VoiceCommandAction {
  const VoiceCommandAction({
    required this.type,
    this.searchQuery,
    required this.summary,
  });

  final VoiceActionType type;
  final String? searchQuery;
  final String summary;
}

/// Parses spoken English or Amharic phrases into actionable app commands.
abstract final class VoiceCommandParser {
  static VoiceCommandAction parse(String rawText) {
    final text = rawText.trim();
    final lower = text.toLowerCase();

    if (lower.isEmpty) {
      return const VoiceCommandAction(
        type: VoiceActionType.openExplore,
        summary: 'Opening Explore',
      );
    }

    if (lower.contains('appointment') ||
        lower.contains('booking') ||
        lower.contains('history') ||
        text.contains('ቀጠሮ')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openAppointments,
        summary: 'Opening your appointments',
      );
    }

    if (lower.contains('notification') ||
        lower.contains('alert') ||
        text.contains('ማሳወቂያ')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openNotifications,
        summary: 'Opening notifications',
      );
    }

    if (lower.contains('setting') ||
        lower.contains('language') ||
        lower.contains('theme') ||
        text.contains('ቅንብር')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openSettings,
        summary: 'Opening settings',
      );
    }

    if (lower.contains('profile') ||
        lower.contains('account') ||
        text.contains('መገለጫ')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openProfile,
        summary: 'Opening your profile',
      );
    }

    // Extract search terms from phrases like:
    // "Search for a cardiologist", "Find hospitals in Addis Ababa", "Find hospitals near me"
    if (lower.contains('near me') || lower.contains('nearby')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openExplore,
        summary: 'Showing nearby facilities',
      );
    }

    final inMatch = RegExp(
      r'(?:in|at)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (inMatch != null) {
      final query = inMatch.group(1)!.trim();
      if (query.isNotEmpty) {
        return VoiceCommandAction(
          type: VoiceActionType.search,
          searchQuery: query,
          summary: 'Searching for $query',
        );
      }
    }

    final searchMatch = RegExp(
      r'^(?:search(?:\s+for)?|find(?:\s+me)?|look\s+for)\s+(?:a|an|the)?\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (searchMatch != null) {
      final query = searchMatch.group(1)!.trim();
      if (query.isNotEmpty &&
          query.toLowerCase() != 'hospitals' &&
          query.toLowerCase() != 'hospital' &&
          query.toLowerCase() != 'clinics' &&
          query.toLowerCase() != 'clinic') {
        return VoiceCommandAction(
          type: VoiceActionType.search,
          searchQuery: query,
          summary: 'Searching for $query',
        );
      }
      return const VoiceCommandAction(
        type: VoiceActionType.openExplore,
        summary: 'Opening Explore facilities',
      );
    }

    if (lower.contains('explore') ||
        lower.contains('hospital') ||
        lower.contains('clinic') ||
        text.contains('ሆስፒታል') ||
        text.contains('ተቋም')) {
      return const VoiceCommandAction(
        type: VoiceActionType.openExplore,
        summary: 'Opening Explore facilities',
      );
    }

    return VoiceCommandAction(
      type: VoiceActionType.search,
      searchQuery: text,
      summary: 'Searching for $text',
    );
  }
}

/// Broadcast bus for dispatching parsed voice commands to the active shell.
abstract final class VoiceCommandBus {
  static final StreamController<VoiceCommandAction> _controller =
      StreamController<VoiceCommandAction>.broadcast();

  static Stream<VoiceCommandAction> get stream => _controller.stream;

  static void dispatch(VoiceCommandAction action) {
    if (!_controller.isClosed) {
      _controller.add(action);
    }
  }
}

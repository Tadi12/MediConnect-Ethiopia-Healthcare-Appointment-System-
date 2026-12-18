import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/notification_api_client.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.initialItems,
  });

  final String accessToken;
  final NotificationGateway api;
  final List<NotificationItem>? initialItems;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationItem> _items = [];
  bool _loading = true;
  String? _error;
  bool _unreadOnly = false;
  bool _spokeUnread = false;

  void _speakNotification(String title, String body) {
    final services = AppServices.maybeOf(context);
    final settings = context.read<AppSettingsCubit>().state;
    final lang = settings.voiceLanguage == AppLanguage.am ? 'am' : 'en';
    services?.voiceOutput?.speak('$title. $body', languageCode: lang);
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialItems != null) {
      _items = widget.initialItems!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.api.listNotifications(
        accessToken: widget.accessToken,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
      if (!_spokeUnread && mounted) {
        final settings = context.read<AppSettingsCubit>().state;
        final unread = items.where((n) => !n.isRead).toList();
        if (unread.isNotEmpty) {
          AppHaptics.impact(context);
        }
        if (settings.voiceAssistance && settings.spokenNotifications) {
          if (unread.isNotEmpty) {
            _spokeUnread = true;
            final lang = settings.language;
    final s = AppStrings(lang);
    final isAm = lang == AppLanguage.am;
            final first = unread.first;
            _speakNotification(
              isAm ? first.titleAm : first.titleEn,
              isAm ? first.bodyAm : first.bodyEn,
            );
          }
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load notifications. Check your connection.';
      });
    }
  }

  Future<void> _markRead(NotificationItem item) async {
    if (item.isRead) return;
    try {
      await widget.api.markRead(
        accessToken: widget.accessToken,
        notificationId: item.notificationId,
      );
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (n) => n.notificationId == item.notificationId
                  ? NotificationItem(
                      notificationId: n.notificationId,
                      titleEn: n.titleEn,
                      titleAm: n.titleAm,
                      bodyEn: n.bodyEn,
                      bodyAm: n.bodyAm,
                      isRead: true,
                      createdAt: n.createdAt,
                    )
                  : n,
            )
            .toList();
      });
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    for (final item in _items.where((n) => !n.isRead).toList()) {
      await _markRead(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final lang = settings.language;
    final s = AppStrings(lang);
    final isAm = lang == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final unreadCount = _items.where((n) => !n.isRead).length;
    final visible = _unreadOnly
        ? _items.where((n) => !n.isRead).toList()
        : _items;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return RefreshIndicator(
              onRefresh: _load,
              child: MediConnectTealPage(
                header: MediConnectTealHeader(
                  centerTitle: true,
                  title: s.t('Notifications'),
                  onBack: () => Navigator.of(context).maybePop(),
                  trailing: unreadCount > 0
                      ? StitchIconButton(
                          icon: Icons.done_all_rounded,
                          tooltip: s.t('Mark all read'),
                          onTeal: true,
                          visualSize: 38,
                          iconSize: 20,
                          onPressed: _markAllRead,
                        )
                      : null,
                ),
                bodyBackgroundColor: c.surface1,
                body: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(edge, Space.s20, edge, Space.s32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Filter Chips matching Stitch notifications/code.html
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  ChoiceChip(
                    label: Text(
                      '${s.t('All')} (${_items.length})',
                    ),
                    selected: !_unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = false),
                    selectedColor: c.brand,
                    labelStyle: t.labelMedium?.copyWith(
                      color: !_unreadOnly ? c.onBrand : c.text1,
                    ),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: !_unreadOnly ? c.brand : c.borderSubtle,
                    ),
                    showCheckmark: false,
                  ),
                  ChoiceChip(
                    label: Text(
                      '${s.t('Unread')} ($unreadCount)',
                    ),
                    selected: _unreadOnly,
                    onSelected: (_) => setState(() => _unreadOnly = true),
                    selectedColor: c.brand,
                    labelStyle: t.labelMedium?.copyWith(
                      color: _unreadOnly ? c.onBrand : c.text1,
                    ),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: _unreadOnly ? c.brand : c.borderSubtle,
                    ),
                    showCheckmark: false,
                  ),
                ],
              ),
              const SizedBox(height: Space.s16),

              if (_loading)
                const StructuredListSkeleton(itemCount: 4)
              else if (_error != null)
                StitchErrorState(
                  title: s.pick(
                    en: 'Unable to load notifications',
                    am: 'መጫን አልተቻለም',
                    om: 'Beeksisawwan fe’uu hin dandeenye',
                    ti: 'መፍለጢታት ምጽዓን ኣይተኻእለን',
                  ),
                  message: _error!,
                  onRetry: _load,
                )
              else if (visible.isEmpty)
                StitchEmptyState(
                  icon: Icons.notifications_none_rounded,
                  actionLabel: s.pick(
                    en: 'Return to Home',
                    am: 'ወደ መነሻ ተመለስ',
                    om: 'Gara manaatti deebi’i',
                    ti: 'ናብ መበገሲ ተመለስ',
                  ),
                  onAction: () => Navigator.of(context).maybePop(),
                  title: s.t("You're all caught up"),
                  subtitle: s.pick(
                    en: 'Appointment approvals, reminders, and updates will appear here.',
                    am: 'የቀጠሮ ዝማኔዎች እዚህ ይታያሉ።',
                    om: 'Haaromsi beellamaa fi yaadachiisni asitti mul’atu.',
                    ti: 'ሓበሬታታትን መዘኻኸሪታትን ቆጸራ ኣብዚ ክረኣዩ እዮም።',
                  ),
                )
              else
                ...visible.map((item) {
                  final title = isAm ? item.titleAm : item.titleEn;
                  final body = isAm ? item.bodyAm : item.bodyEn;
                  final isConfirmed =
                      title.toLowerCase().contains('confirm') ||
                      title.toLowerCase().contains('approv');
                  final isPending =
                      title.toLowerCase().contains('request') ||
                      title.toLowerCase().contains('pending');
                  final iconBg = isConfirmed
                      ? c.successContainer
                      : isPending
                      ? c.warningContainer
                      : c.primaryContainer;
                  final iconFg = isConfirmed
                      ? c.success
                      : isPending
                      ? c.warning
                      : c.brand;
                  final iconData = isConfirmed
                      ? Icons.check_circle_outline_rounded
                      : isPending
                      ? Icons.hourglass_top_rounded
                      : Icons.notifications_outlined;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: Space.s12),
                    child: StitchCard(
                      onTap: () => _markRead(item),
                      borderColor: item.isRead ? c.borderSubtle : c.brand,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: iconBg,
                              borderRadius: Radii.md,
                            ),
                            child: Icon(iconData, color: iconFg, size: 22),
                          ),
                          const SizedBox(width: Space.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: FitText(
                                        title,
                                        style: t.titleSmall,
                                      ),
                                    ),
                                    AnimatedScale(
                                      scale: item.isRead ? 0 : 1,
                                      duration: AppMotion.medium,
                                      curve: AppMotion.ease,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        margin: const EdgeInsets.only(
                                          left: Space.s8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.secondary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    if (settings.voiceAssistance &&
                                        settings.spokenNotifications)
                                      IconButton(
                                        tooltip: s.t('Read aloud'),
                                        onPressed: () =>
                                            _speakNotification(title, body),
                                        icon: Icon(
                                          Icons.volume_up_outlined,
                                          size: 18,
                                          color: c.brand,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: Space.s4),
                                Text(
                                  body,
                                  style: t.bodyMedium?.copyWith(color: c.text2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

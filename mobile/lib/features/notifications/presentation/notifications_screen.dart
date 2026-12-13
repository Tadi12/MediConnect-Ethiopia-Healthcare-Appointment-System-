import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/animation/animated_controls.dart';
import '../../../design/animation/animated_states.dart';
import '../../../design/animation/app_motion.dart';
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
    final isAm =
        context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final unreadCount = _items.where((n) => !n.isRead).length;
    final visible = _unreadOnly
        ? _items.where((n) => !n.isRead).toList()
        : _items;

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(Space.s16),
            children: [
              // Stitch Header
              StaggeredEntrance(
                index: 0,
                // A Row (not a Wrap) so "Mark all read" stays trailing on the
                // header line instead of wrapping alone under the back button.
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    StitchIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FitText(
                            isAm ? 'ማሳወቂያዎች' : 'Notifications',
                            style: t.headlineSmall,
                          ),
                          const SizedBox(height: Space.s2),
                          Text(
                            isAm
                                ? 'የቀጠሮ ዝማኔዎች እና የክሊኒክ ማስታወሻዎች'
                                : 'Appointment updates & clinic reminders',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                        ],
                      ),
                    ),
                    // Loose-flexed so the header row cannot overflow at
                    // narrow widths / large text scales; label scales down.
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: appMotionDuration(context, AppMotion.medium),
                        switchInCurve: AppMotion.ease,
                        switchOutCurve: AppMotion.ease,
                        transitionBuilder: appFadeSlideTransition,
                        child: unreadCount > 0
                            ? TextButton(
                                key: const ValueKey('mark-all'),
                                onPressed: _markAllRead,
                                child: FitText(
                                  isAm ? 'ሁሉንም አንብብ' : 'Mark all read',
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('mark-all-idle'),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s16),

              // Filter Chips matching Stitch notifications/code.html
              StaggeredEntrance(
                index: 1,
                child: Wrap(
                  spacing: Space.s8,
                  runSpacing: Space.s8,
                  children: [
                    ChoiceChip(
                      label: Text(
                        isAm
                            ? 'ሁሉም (${_items.length})'
                            : 'All (${_items.length})',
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
                        isAm
                            ? 'ያልተነበቡ ($unreadCount)'
                            : 'Unread ($unreadCount)',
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
              ),
              const SizedBox(height: Space.s16),

              if (_loading)
                const Column(
                  children: [
                    StaticLoadingCard(height: 72),
                    SizedBox(height: Space.s12),
                    StaticLoadingCard(height: 72),
                    SizedBox(height: Space.s12),
                    StaticLoadingCard(height: 72),
                  ],
                )
              else if (_error != null)
                StitchErrorState(
                  title: isAm ? 'መጫን አልተቻለም' : 'Unable to load notifications',
                  message: _error!,
                  onRetry: _load,
                )
              else if (visible.isEmpty)
                AnimatedEmptyState(
                  icon: Icons.notifications_none_rounded,
                  actionLabel: isAm ? 'ወደ መነሻ ተመለስ' : 'Return to Home',
                  onAction: () => Navigator.of(context).maybePop(),
                  title: isAm ? 'ምንም ማሳወቂያ የለም' : "You're all caught up",
                  subtitle: isAm ? 'የቀጠሮ ዝማኔዎች እዚህ ይታያሉ።' : 'Appointment approvals, reminders, and updates will appear here.',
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

                  return AnimatedCard(
                    index: visible.indexOf(item),
                    child: Padding(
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
                                        duration: appMotionDuration(
                                          context,
                                          AppMotion.medium,
                                        ),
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
                                    ],
                                  ),
                                  const SizedBox(height: Space.s4),
                                  Text(
                                    body,
                                    style: t.bodyMedium?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

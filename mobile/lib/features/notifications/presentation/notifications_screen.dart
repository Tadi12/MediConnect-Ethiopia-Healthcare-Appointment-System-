import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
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
      final items =
          await widget.api.listNotifications(accessToken: widget.accessToken);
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
            .map((n) => n.notificationId == item.notificationId
                ? NotificationItem(
                    notificationId: n.notificationId,
                    titleEn: n.titleEn,
                    titleAm: n.titleAm,
                    bodyEn: n.bodyEn,
                    bodyAm: n.bodyAm,
                    isRead: true,
                    createdAt: n.createdAt,
                  )
                : n)
            .toList();
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isAm =
        context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const MediConnectLogo(size: 24),
            const SizedBox(width: Space.s8),
            Expanded(child: Text(isAm ? 'ማሳወቂያዎች' : 'Notifications')),
          ],
        ),
        actions: [
          Semantics(
            label: 'Refresh notifications',
            button: true,
            child: IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_outlined),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              child: _buildBody(edge, isAm, t, c),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(double edge, bool isAm, TextTheme t, AppColors c) {
    if (_loading) {
      return const Center(
        key: ValueKey('loading'),
        child: CircularProgressIndicator(),
      );
    }
    if (_error != null) {
      return Center(
        key: ValueKey('error-$_error'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: EdgeInsets.all(edge),
            child: AuthFeedbackBanner(message: _error!),
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return ListView(
        key: const ValueKey('empty'),
        padding: EdgeInsets.all(edge),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Text(
                    isAm ? 'ምንም ማሳወቂያ የለም።' : 'No notifications yet.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      key: ValueKey('list-${_items.length}'),
      padding: EdgeInsets.all(edge),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: Space.s12),
      itemBuilder: (context, i) {
        final item = _items[i];
        final title = isAm ? item.titleAm : item.titleEn;
        final body = isAm ? item.bodyAm : item.bodyEn;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Card(
              child: InkWell(
                borderRadius: Radii.lg,
                onTap: () => _markRead(item),
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (!item.isRead) ...[
                            Semantics(
                              label: 'Unread',
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: c.brand,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: Space.s8),
                          ],
                          Expanded(
                            child: Text(title, style: t.titleSmall),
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
              ),
            ),
          ),
        );
      },
    );
  }
}

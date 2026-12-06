import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/tokens.dart';
import '../domain/auth_models.dart';
import 'auth_bloc.dart';

class HomeShellScreen extends StatefulWidget {
  const HomeShellScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final nowEat = toEatTime(DateTime.now().toUtc());
    final dateText = settings.calendar == CalendarPreference.ec
        ? EthiopianDate.fromGregorian(nowEat).format(amharic: s.isAm)
        : '${nowEat.year}-${nowEat.month.toString().padLeft(2, '0')}-${nowEat.day.toString().padLeft(2, '0')}';

    final destinations = <NavigationDestination>[
      NavigationDestination(
        icon: const Icon(Icons.local_hospital_outlined),
        label: s.homeTab,
      ),
      NavigationDestination(
        icon: const Icon(Icons.calendar_today_outlined),
        label: s.bookingsTab,
      ),
      NavigationDestination(
        icon: const Icon(Icons.person_outline),
        label: s.profileTab,
      ),
    ];

    Widget bodyContent() {
      if (_selectedIndex == 2) {
        return ListView(
          padding: const EdgeInsets.all(Space.s16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.session.user.email, style: t.titleMedium),
                    const SizedBox(height: Space.s4),
                    Text(
                      '${widget.session.user.phoneE164} · ${widget.session.user.role.displayName}',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            ListTile(
              leading: const Icon(Icons.translate_outlined),
              title: Text(s.languageLabel),
              trailing: Text(
                settings.language == AppLanguage.en ? 'English' : 'አማርኛ',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
              onTap: () => context.read<AppSettingsCubit>().toggleLanguage(),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.event_outlined),
              title: Text(s.calendarLabel),
              trailing: Text(
                settings.calendar == CalendarPreference.gc ? 'Gregorian' : "Ge'ez",
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
              onTap: () => context.read<AppSettingsCubit>().toggleCalendar(),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.brightness_6_outlined),
              title: Text(s.themeLabel),
              trailing: Text(
                settings.themeMode == ThemeMode.dark ? 'Dark' : 'Light',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
              onTap: () => context.read<AppSettingsCubit>().toggleThemeMode(),
            ),
            const SizedBox(height: Space.s24),
            OutlinedButton.icon(
              onPressed: () =>
                  context.read<AuthBloc>().add(const AuthLogoutRequested()),
              icon: const Icon(Icons.logout_outlined),
              label: Text(s.signOut),
            ),
          ],
        );
      }

      return ListView(
        padding: const EdgeInsets.all(Space.s16),
        children: [
          Text(s.appTitle, style: t.headlineSmall),
          const SizedBox(height: Space.s4),
          Text(
            dateText,
            style: t.bodyMedium?.copyWith(
              color: c.text2,
              fontFeatures: AppType.tabular,
            ),
          ),
          const SizedBox(height: Space.s16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _selectedIndex == 0
                        ? 'Facility & Doctor Discovery'
                        : 'My Appointments',
                    style: t.titleMedium,
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    _selectedIndex == 0
                        ? 'Verified clinics, doctors, and map pins will appear here in Phase 8.'
                        : 'Upcoming bookings, history, and QR E-Tickets will appear here in Phase 8.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isExpanded = constraints.maxWidth >= 840;
        return Scaffold(
          appBar: AppBar(title: Text(s.appTitle)),
          body: SafeArea(
            child: isExpanded
                ? Row(
                    children: [
                      NavigationRail(
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: (i) =>
                            setState(() => _selectedIndex = i),
                        labelType: NavigationRailLabelType.all,
                        destinations: destinations
                            .map((d) => NavigationRailDestination(
                                  icon: d.icon,
                                  label: Text(d.label),
                                ))
                            .toList(),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: bodyContent()),
                    ],
                  )
                : bodyContent(),
          ),
          bottomNavigationBar: isExpanded
              ? null
              : SafeArea(
                  top: false,
                  child: NavigationBar(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (i) =>
                        setState(() => _selectedIndex = i),
                    destinations: destinations,
                  ),
                ),
        );
      },
    );
  }
}

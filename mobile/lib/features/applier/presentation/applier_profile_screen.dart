import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/data/user_profile_api_client.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/domain/user_profile.dart';
import '../../auth/presentation/auth_bloc.dart';
import '../../auth/presentation/change_password_screen.dart';
import '../../auth/presentation/edit_profile_screen.dart';
import '../../auth/presentation/settings_screen.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import '../../facility_registration/domain/facility_application.dart';
import 'widgets/applier_status_widgets.dart';

class ApplierProfileScreen extends StatefulWidget {
  const ApplierProfileScreen({
    super.key,
    required this.session,
    required this.gateway,
    required this.profileGateway,
    this.onBack,
  });

  final AuthSession session;
  final FacilityApplicationGateway gateway;
  final UserProfileGateway profileGateway;
  final VoidCallback? onBack;

  @override
  State<ApplierProfileScreen> createState() => _ApplierProfileScreenState();
}

class _ApplierProfileScreenState extends State<ApplierProfileScreen> {
  UserProfile? _profile;
  FacilityApplication? _latest;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await widget.profileGateway.getMyProfile(
        accessToken: widget.session.accessToken,
      );
      FacilityApplication? latest;
      try {
        final items = await widget.gateway.listMine(
          accessToken: widget.session.accessToken,
        );
        if (items.isNotEmpty) {
          final sorted = [...items]
            ..sort(
              (a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(0)).compareTo(
                a.updatedAt ?? a.createdAt ?? DateTime(0),
              ),
            );
          latest = sorted.first;
        }
      } catch (_) {
        latest = null;
      }
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _latest = latest;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errorMessageOf(e);
        _loading = false;
      });
    }
  }

  Future<void> _openEditProfile() async {
    final updated = await Navigator.of(context).push<UserProfile>(
      MaterialPageRoute<UserProfile>(
        builder: (_) => EditProfileScreen(
          accessToken: widget.session.accessToken,
          role: UserRole.applier,
          gateway: widget.profileGateway,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _profile = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final profile = _profile;
    final displayName = profile?.fullName?.trim().isNotEmpty == true
        ? profile!.fullName!.trim()
        : widget.session.user.email;
    final phone = profile?.phoneE164?.trim();
    final latest = _latest;
    final photoUrl = profile?.profilePictureUrl;
    final languageLabel = switch (settings.language) {
      AppLanguage.en => 'English',
      AppLanguage.am => 'አማርኛ',
      AppLanguage.om => 'Afaan Oromoo',
      AppLanguage.ti => 'ትግርኛ',
    };

    Widget infoField(String label, String value, {bool tabular = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.bodySmall?.copyWith(color: c.text3)),
            const SizedBox(height: Space.s4),
            Text(
              value,
              style: t.titleSmall?.copyWith(
                color: c.text1,
                fontFeatures: tabular ? AppType.tabular : null,
              ),
            ),
          ],
        ),
      );
    }

    final avatarWidget = (photoUrl != null && photoUrl.isNotEmpty)
        ? ClipOval(
            child: SizedBox.square(
              dimension: 88,
              child: Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    StitchAvatar(name: displayName, size: 88),
              ),
            ),
          )
        : StitchAvatar(name: displayName, size: 88);

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.t('Profile'),
            onBack: widget.onBack,
            trailing: StitchIconButton(
              icon: Icons.edit_outlined,
              tooltip: s.t('Edit Profile'),
              onPressed: _openEditProfile,
              filledWhite: true,
              visualSize: 40,
              iconSize: 20,
            ),
          ),
          onRefresh: _load,
          bodyBackgroundColor: c.surface1,
          body: _loading
              ? const ProfileScreenSkeleton()
              : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: StitchErrorState(
                    title: s.pick(
                      en: 'Could not load profile',
                      am: 'መገለጫን መጫን አልተቻለም',
                      om: 'Profaayilii fe\'uun hin danda\'amne',
                      ti: 'መገለጺ ምጽዓን ኣይተኻእለን',
                    ),
                    message: _error!,
                    retryLabel: s.t('Try again'),
                    onRetry: _load,
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.s16,
                        Space.s24,
                        Space.s16,
                        Space.s32,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Semantics(
                              button: true,
                              label: s.t('Change profile photo'),
                              child: InkWell(
                                onTap: _openEditProfile,
                                borderRadius: Radii.full,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    avatarWidget,
                                    Positioned.fill(
                                      child: Align(
                                        alignment: Alignment.bottomRight,
                                        child: SizedBox.square(
                                          dimension: 32,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: c.brand,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: c.surface1,
                                                width: 2,
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.camera_alt_outlined,
                                              size: 16,
                                              color: c.onBrand,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: Space.s16),
                          Text(
                            displayName,
                            textAlign: TextAlign.center,
                            style: t.titleLarge?.copyWith(color: c.text1),
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            allowBreaks(widget.session.user.email),
                            textAlign: TextAlign.center,
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s8),
                          Center(
                            child: StitchStatusBadge(
                              label: s.t('Applier'),
                              tone: StitchBadgeTone.info,
                            ),
                          ),
                          const SizedBox(height: Space.s24),
                          Container(
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: Radii.lg,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                infoField(
                                  s.t('Phone'),
                                  phone != null && phone.isNotEmpty
                                      ? phone
                                      : s.t('Not provided'),
                                  tabular: true,
                                ),
                                const Divider(height: 1),
                                infoField(
                                  s.t('Email'),
                                  allowBreaks(widget.session.user.email),
                                ),
                                const Divider(height: 1),
                                infoField(
                                  s.pick(
                                    en: 'Application reference',
                                    am: 'የማመልከቻ ማጣቀሻ',
                                    om: 'Wabii iyyannoo',
                                    ti: 'መወከሲ መመልከቻ',
                                  ),
                                  latest?.applicationReference ??
                                      s.pick(
                                        en: 'Not applied',
                                        am: 'አላመለከቱም',
                                        om: 'Hin iyyatamne',
                                        ti: 'ኣይተመልከተን',
                                      ),
                                  tabular: true,
                                ),
                                const Divider(height: 1),
                                infoField(s.t('Language'), languageLabel),
                                const Divider(height: 1),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Space.s16,
                                    vertical: Space.s12,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.pick(
                                          en: 'Application status',
                                          am: 'የማመልከቻ ሁኔታ',
                                          om: 'Haala iyyannoo',
                                          ti: 'ኩነታት መመልከቻ',
                                        ),
                                        style: t.bodySmall?.copyWith(
                                          color: c.text3,
                                        ),
                                      ),
                                      const SizedBox(height: Space.s8),
                                      ApplierStatusChip(
                                        status: latest?.status,
                                        lang: s.lang,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: Space.s16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.s4,
                            ),
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: Radii.lg,
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: Icon(
                                      Icons.settings_outlined,
                                      size: 20,
                                      color: c.brand,
                                    ),
                                    title: Text(s.t('Settings')),
                                    subtitle: Text(
                                      s.t(
                                        'Calendar, language, theme, and accessibility',
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_outlined,
                                    ),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const SettingsScreen(),
                                      ),
                                    ),
                                  ),
                                  const Divider(height: 1),
                                  ListTile(
                                    leading: Icon(
                                      Icons.lock_outline,
                                      size: 20,
                                      color: c.brand,
                                    ),
                                    title: Text(s.t('Change password')),
                                    trailing: const Icon(
                                      Icons.chevron_right_outlined,
                                    ),
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => ChangePasswordScreen(
                                          accessToken:
                                              widget.session.accessToken,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: Space.s24),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: c.errorContainer,
                              foregroundColor: c.danger,
                              elevation: 0,
                            ),
                            onPressed: () => context.read<AuthBloc>().add(
                              const AuthLogoutRequested(),
                            ),
                            icon: const Icon(Icons.logout_outlined, size: 20),
                            label: Text(s.t('Sign out')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

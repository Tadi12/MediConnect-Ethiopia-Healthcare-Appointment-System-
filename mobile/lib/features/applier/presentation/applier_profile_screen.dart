import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/data/user_profile_api_client.dart';
import '../../auth/domain/auth_models.dart';
import '../../auth/domain/user_profile.dart';
import '../../auth/presentation/auth_bloc.dart';
import '../../auth/presentation/edit_profile_screen.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import '../../facility_registration/domain/facility_application.dart';
import '../../facility_registration/presentation/facility_application_widgets.dart';
import 'widgets/applier_status_widgets.dart';

class ApplierProfileScreen extends StatefulWidget {
  const ApplierProfileScreen({
    super.key,
    required this.session,
    required this.gateway,
    required this.profileGateway,
  });

  final AuthSession session;
  final FacilityApplicationGateway gateway;
  final UserProfileGateway profileGateway;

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
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final profile = _profile;
    final displayName = profile?.fullName?.trim().isNotEmpty == true
        ? profile!.fullName!.trim()
        : widget.session.user.email;
    final phone = profile?.phoneE164?.trim();
    final latest = _latest;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? StitchErrorState(
                title: 'Could not load profile',
                message: _error!,
                retryLabel: 'Try again',
                onRetry: _load,
              )
            : ListView(
                padding: const EdgeInsets.all(Space.s16),
                children: [
                  Center(child: StitchAvatar(name: displayName, size: 64)),
                  const SizedBox(height: Space.s12),
                  Text(
                    displayName,
                    textAlign: TextAlign.center,
                    style: t.titleMedium,
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    widget.session.user.email,
                    textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Applier',
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(color: c.text3),
                  ),
                  const SizedBox(height: Space.s24),
                  StitchCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FacilityApplicationKeyValueRow(
                          label: 'Full name',
                          value: displayName,
                        ),
                        FacilityApplicationKeyValueRow(
                          label: 'Email',
                          value: widget.session.user.email,
                        ),
                        FacilityApplicationKeyValueRow(
                          label: 'Phone number',
                          value: phone != null && phone.isNotEmpty
                              ? phone
                              : 'Not provided',
                        ),
                        FacilityApplicationKeyValueRow(
                          label: 'Application reference',
                          value: latest?.applicationReference ?? 'Not applied',
                        ),
                        const SizedBox(height: Space.s8),
                        Text('Application status', style: t.labelLarge),
                        const SizedBox(height: Space.s8),
                        ApplierStatusChip(status: latest?.status, isAm: isAm),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton.icon(
                    onPressed: _openEditProfile,
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Profile'),
                  ),
                  const SizedBox(height: Space.s24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: c.errorContainer,
                      foregroundColor: c.onErrorContainer,
                      side: BorderSide(color: c.danger),
                    ),
                    onPressed: () => context.read<AuthBloc>().add(
                      const AuthLogoutRequested(),
                    ),
                    icon: const Icon(Icons.logout_outlined),
                    label: const Text('Sign out'),
                  ),
                ],
              ),
      ),
    );
  }
}

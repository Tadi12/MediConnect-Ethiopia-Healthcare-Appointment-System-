import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/data/user_profile_api_client.dart';
import '../../auth/domain/auth_models.dart';
import '../../facility_registration/data/facility_application_api_client.dart';
import '../../facility_registration/domain/facility_application.dart';
import '../../facility_registration/presentation/applicant_application_details_screen.dart';
import '../../facility_registration/presentation/applicant_applications_screen.dart';
import '../../facility_registration/presentation/facility_application_widgets.dart';
import 'widgets/applier_status_widgets.dart';

class ApplierHomeScreen extends StatefulWidget {
  const ApplierHomeScreen({
    super.key,
    required this.session,
    required this.gateway,
    this.profileGateway,
    required this.onStartApplication,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final AuthSession session;
  final FacilityApplicationGateway gateway;
  final UserProfileGateway? profileGateway;
  final VoidCallback onStartApplication;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<ApplierHomeScreen> createState() => _ApplierHomeScreenState();
}

class _ApplierHomeScreenState extends State<ApplierHomeScreen> {
  List<FacilityApplication> _applications = const [];
  String? _displayName;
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
      final items = await widget.gateway.listMine(
        accessToken: widget.session.accessToken,
      );
      String? name;
      final profileGateway = widget.profileGateway;
      if (profileGateway != null) {
        try {
          final profile = await profileGateway.getMyProfile(
            accessToken: widget.session.accessToken,
          );
          name = profile.fullName;
        } catch (_) {
          name = null;
        }
      }
      if (!mounted) return;
      setState(() {
        _applications = items;
        _displayName = name;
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

  FacilityApplication? get _latest {
    if (_applications.isEmpty) return null;
    final sorted = [..._applications]
      ..sort(
        (a, b) => (b.updatedAt ?? b.createdAt ?? DateTime(0)).compareTo(
          a.updatedAt ?? a.createdAt ?? DateTime(0),
        ),
      );
    return sorted.first;
  }

  Future<void> _openDetails(FacilityApplication app) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ApplicantApplicationDetailsScreen(
          accessToken: widget.session.accessToken,
          gateway: widget.gateway,
          applicationId: app.applicationId,
        ),
      ),
    );
    await _load();
  }

  Future<void> _openAllApplications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ApplicantApplicationsScreen(
          accessToken: widget.session.accessToken,
          gateway: widget.gateway,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final latest = _latest;
    final name = _displayName?.trim().isNotEmpty == true
        ? _displayName!.trim()
        : widget.session.user.email;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            greeting: 'Welcome, $name',
            title: 'Application status',
            subtitle: 'Track your facility application here.',
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Refresh',
                onPressed: _load,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: _loading
              ? const Padding(
                  padding: EdgeInsets.all(Space.s24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: StitchErrorState(
                    title: 'Could not load application status',
                    message: _error!,
                    retryLabel: 'Try again',
                    onRetry: _load,
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.s16,
                        Space.s20,
                        Space.s16,
                        Space.s32,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                  if (latest == null) ...[
                    StitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ApplierStatusChip(status: null, isAm: isAm),
                          const SizedBox(height: Space.s12),
                          Text(
                            'You have not submitted a facility application yet.',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s16),
                          FilledButton.icon(
                            onPressed: widget.onStartApplication,
                            icon: const Icon(Icons.add_outlined),
                            label: const Text('Start an application'),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    StitchCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(latest.facilityName, style: t.titleSmall),
                          const SizedBox(height: Space.s12),
                          ApplierStatusChip(status: latest.status, isAm: isAm),
                          const SizedBox(height: Space.s12),
                          FacilityApplicationKeyValueRow(
                            label: 'Reference number',
                            value: latest.applicationReference,
                          ),
                          FacilityApplicationKeyValueRow(
                            label: 'Submitted',
                            value: facilityApplicationDateLabel(
                              latest.submittedAt ?? latest.createdAt,
                            ),
                          ),
                          FacilityApplicationKeyValueRow(
                            label: 'Last updated',
                            value: facilityApplicationDateLabel(
                              latest.updatedAt,
                            ),
                          ),
                          FacilityApplicationKeyValueRow(
                            label: 'Facility',
                            value: '${latest.facilityType} · ${latest.city}',
                          ),
                          if (latest.rejectionReason != null) ...[
                            const SizedBox(height: Space.s12),
                            Text('Decision', style: t.labelLarge),
                            const SizedBox(height: Space.s4),
                            Text(
                              latest.rejectionReason!,
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ],
                          if (latest.infoRequestMessage != null) ...[
                            const SizedBox(height: Space.s12),
                            Text(
                              'Additional information requested',
                              style: t.labelLarge,
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              latest.infoRequestMessage!,
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              'Open the application to provide the requested information.',
                              style: t.bodySmall?.copyWith(color: c.text3),
                            ),
                          ],
                          if (latest.status ==
                              FacilityApplicationStatus.approved) ...[
                            const SizedBox(height: Space.s12),
                            Text(
                              latest.representativeEmail != null
                                  ? 'Next step: accept the facility administrator invitation sent to ${latest.representativeEmail}.'
                                  : 'Next step: accept the facility administrator invitation sent to you.',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ],
                          const SizedBox(height: Space.s16),
                          Wrap(
                            spacing: Space.s12,
                            runSpacing: Space.s12,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _openDetails(latest),
                                icon: const Icon(Icons.visibility_outlined),
                                label: const Text('View application'),
                              ),
                              if (latest.isEditable)
                                FilledButton.icon(
                                  onPressed: widget.onStartApplication,
                                  icon: const Icon(Icons.edit_outlined),
                                  label: const Text('Continue application'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: Space.s16),
                  OutlinedButton.icon(
                    onPressed: _openAllApplications,
                    icon: const Icon(Icons.list_outlined),
                    label: const Text('All my applications'),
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

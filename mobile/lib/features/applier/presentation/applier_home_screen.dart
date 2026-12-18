import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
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
    final s = AppStrings(settings.language);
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
            greeting: s.pick(
              en: 'Welcome, $name',
              am: 'እንኳን ደህና መጡ፣ $name',
              om: 'Baga nagaan dhuftan, $name',
              ti: 'እንቋዕ ብደሓን መጻእኩም፣ $name',
            ),
            title: s.pick(
              en: 'Application status',
              am: 'የማመልከቻ ሁኔታ',
              om: 'Haala iyyannoo',
              ti: 'ኩነታት መመልከቻ',
            ),
            subtitle: s.pick(
              en: 'Track your facility application here.',
              am: 'የተቋምዎን ማመልከቻ እዚህ ይከታተሉ።',
              om: 'Iyyannoo dhaabbata keessanii asitti hordofaa.',
              ti: 'መመልከቻ ትካልኩም ኣብዚ ተኸታተሉ።',
            ),
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                icon: Icons.refresh_rounded,
                tooltip: s.t('Refresh'),
                onPressed: _load,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: _loading
              ? const StructuredListSkeleton(itemCount: 3, showLeadingAvatar: false)
              : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: StitchErrorState(
                    title: s.pick(
                      en: 'Could not load application status',
                      am: 'የማመልከቻ ሁኔታን መጫን አልተቻለም',
                      om: 'Haala iyyannoo fe\'uun hin danda\'amne',
                      ti: 'ኩነታት መመልከቻ ምጽዓን ኣይተኻእለን',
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
                          ApplierStatusChip(status: null, lang: s.lang),
                          const SizedBox(height: Space.s12),
                          Text(
                            s.pick(
                              en: 'You have not submitted a facility application yet.',
                              am: 'እስካሁን የተቋም ማመልከቻ አላስገቡም።',
                              om: 'Hanga ammaatti iyyannoo dhaabbataa hin galchine.',
                              ti: 'ክሳብ ሕጂ መመልከቻ ትካል ኣየእተኹምን።',
                            ),
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s16),
                          FilledButton.icon(
                            onPressed: widget.onStartApplication,
                            icon: const Icon(Icons.add_outlined),
                            label: Text(
                              s.pick(
                                en: 'Start an application',
                                am: 'ማመልከቻ ይጀምሩ',
                                om: 'Iyyannoo jalqabi',
                                ti: 'መመልከቻ ጀምር',
                              ),
                            ),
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
                          ApplierStatusChip(status: latest.status, lang: s.lang),
                          const SizedBox(height: Space.s12),
                          FacilityApplicationKeyValueRow(
                            label: s.pick(
                              en: 'Reference number',
                              am: 'የማጣቀሻ ቁጥር',
                              om: 'Lakkoofsa wabii',
                              ti: 'ቁጽሪ መወከሲ',
                            ),
                            value: latest.applicationReference,
                          ),
                          FacilityApplicationKeyValueRow(
                            label: s.pick(
                              en: 'Submitted',
                              am: 'የገባበት',
                              om: 'Kan gale',
                              ti: 'ዝተላእከ',
                            ),
                            value: facilityApplicationDateLabel(
                              latest.submittedAt ?? latest.createdAt,
                            ),
                          ),
                          FacilityApplicationKeyValueRow(
                            label: s.pick(
                              en: 'Last updated',
                              am: 'መጨረሻ የተሻሻለው',
                              om: 'Yeroo dhumaa kan haaromfame',
                              ti: 'መወዳእታ ዝተመሓየሸ',
                            ),
                            value: facilityApplicationDateLabel(
                              latest.updatedAt,
                            ),
                          ),
                          FacilityApplicationKeyValueRow(
                            label: s.pick(
                              en: 'Facility',
                              am: 'ተቋም',
                              om: 'Dhaabbata',
                              ti: 'ትካል',
                            ),
                            value: '${latest.facilityType} · ${latest.city}',
                          ),
                          if (latest.rejectionReason != null) ...[
                            const SizedBox(height: Space.s12),
                            Text(
                              s.pick(
                                en: 'Decision',
                                am: 'ውሳኔ',
                                om: 'Murtoo',
                                ti: 'ውሳነ',
                              ),
                              style: t.labelLarge,
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              latest.rejectionReason!,
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ],
                          if (latest.infoRequestMessage != null) ...[
                            const SizedBox(height: Space.s12),
                            Text(
                              s.pick(
                                en: 'Additional information requested',
                                am: 'ተጨማሪ መረጃ ተጠይቋል',
                                om: 'Odeeffannoon dabalataa gaafatameera',
                                ti: 'ተወሳኺ ሓበሬታ ተሓቲቱ',
                              ),
                              style: t.labelLarge,
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              latest.infoRequestMessage!,
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              s.pick(
                                en: 'Open the application to provide the requested information.',
                                am: 'የተጠየቀውን መረጃ ለመስጠት ማመልከቻውን ይክፈቱ።',
                                om: 'Odeeffannoo gaafatame kennuuf iyyannoo banaa.',
                                ti: 'ዝተሓተተ ሓበሬታ ንምሃብ መመልከቻ ክፈቱ።',
                              ),
                              style: t.bodySmall?.copyWith(color: c.text3),
                            ),
                          ],
                          if (latest.status ==
                              FacilityApplicationStatus.approved) ...[
                            const SizedBox(height: Space.s12),
                            Text(
                              latest.representativeEmail != null
                                  ? s.pick(
                                      en: 'Next step: accept the facility administrator invitation sent to ${latest.representativeEmail}.',
                                      am: 'ቀጣይ እርምጃ፡ ወደ ${latest.representativeEmail} የተላከውን የተቋም አስተዳዳሪ ግብዣ ይቀበሉ።',
                                      om: 'Tarkaanfii itti aanu: affeerraa bulchaa dhaabbataa gara ${latest.representativeEmail} ergame fudhadhaa.',
                                      ti: 'ዝቕጽል ስጉምቲ፡ ናብ ${latest.representativeEmail} ዝተላእከ ዕድመ ኣመሓዳሪ ትካል ተቐበሉ።',
                                    )
                                  : s.pick(
                                      en: 'Next step: accept the facility administrator invitation sent to you.',
                                      am: 'ቀጣይ እርምጃ፡ ወደ እርስዎ የተላከውን የተቋም አስተዳዳሪ ግብዣ ይቀበሉ።',
                                      om: 'Tarkaanfii itti aanu: affeerraa bulchaa dhaabbataa isiniif ergame fudhadhaa.',
                                      ti: 'ዝቕጽል ስጉምቲ፡ ናባኹም ዝተላእከ ዕድመ ኣመሓዳሪ ትካል ተቐበሉ።',
                                    ),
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
                                label: Text(
                                  s.pick(
                                    en: 'View application',
                                    am: 'ማመልከቻ ይመልከቱ',
                                    om: 'Iyyannoo ilaali',
                                    ti: 'መመልከቻ ርኣዩ',
                                  ),
                                ),
                              ),
                              if (latest.isEditable)
                                FilledButton.icon(
                                  onPressed: widget.onStartApplication,
                                  icon: const Icon(Icons.edit_outlined),
                                  label: Text(
                                    s.pick(
                                      en: 'Continue application',
                                      am: 'ማመልከቻ ይቀጥሉ',
                                      om: 'Iyyannoo itti fufi',
                                      ti: 'መመልከቻ ቀጽሉ',
                                    ),
                                  ),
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
                    label: Text(
                      s.pick(
                        en: 'All my applications',
                        am: 'ሁሉም ማመልከቻዎቼ',
                        om: 'Iyyannoowwan koo hunda',
                        ti: 'ኩሎም መመልከቻታተይ',
                      ),
                    ),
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

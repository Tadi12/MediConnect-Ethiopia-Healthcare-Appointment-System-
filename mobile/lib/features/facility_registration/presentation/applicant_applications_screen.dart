import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/facility_application_api_client.dart';
import '../domain/facility_application.dart';
import 'applicant_application_details_screen.dart';
import 'facility_application_widgets.dart';
import 'facility_registration_screen.dart';

class ApplicantApplicationsScreen extends StatefulWidget {
  const ApplicantApplicationsScreen({
    super.key,
    required this.accessToken,
    required this.gateway,
  });

  final String accessToken;
  final FacilityApplicationGateway gateway;

  @override
  State<ApplicantApplicationsScreen> createState() =>
      _ApplicantApplicationsScreenState();
}

class _ApplicantApplicationsScreenState
    extends State<ApplicantApplicationsScreen> {
  List<FacilityApplication> _applications = const [];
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
        accessToken: widget.accessToken,
      );
      if (!mounted) return;
      setState(() {
        _applications = items;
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

  Future<void> _openForm({String? applicationId}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => FacilityRegistrationScreen(
          accessToken: widget.accessToken,
          gateway: widget.gateway,
          applicationId: applicationId,
        ),
      ),
    );
    if (changed == true) await _load();
  }

  Future<void> _openDetails(FacilityApplication application) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ApplicantApplicationDetailsScreen(
          accessToken: widget.accessToken,
          gateway: widget.gateway,
          applicationId: application.applicationId,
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

    return Scaffold(
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: _load,
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: s.pick(
                en: 'My facility applications',
                am: 'የተቋም ማመልከቻዎቼ',
                om: 'Iyyannoowwan dhaabbataa koo',
                ti: 'መመልከቻታት ትካለይ',
              ),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            body: _loading
                ? const StructuredListSkeleton(
                    itemCount: 3,
                    showLeadingAvatar: false,
                  )
                : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(Space.s24),
                    child: StitchErrorState(
                      title: s.pick(
                        en: 'Could not load applications',
                        am: 'ማመልከቻዎችን መጫን አልተቻለም',
                        om: 'Iyyannoowwan fe\'uun hin danda\'amne',
                        ti: 'መመልከቻታት ምጽዓን ኣይተኻእለን',
                      ),
                      message: _error!,
                      retryLabel: s.t('Try again'),
                      onRetry: _load,
                    ),
                  )
                : _applications.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Space.s24),
                    child: StitchEmptyState(
                      icon: Icons.local_hospital_outlined,
                      title: s.pick(
                        en: 'No applications yet',
                        am: 'ምንም ማመልከቻ የለም',
                        om: 'Hanga ammaatti iyyannoon hin jiru',
                        ti: 'ክሳብ ሕጂ መመልከቻ የለን',
                      ),
                      subtitle: s.pick(
                        en: 'Create a new application to register your healthcare facility.',
                        am: 'የተቋምዎን ምዝገባ ለመጀመር አዲስ ማመልከቻ ይፍጠሩ።',
                        om: 'Dhaabbata fayyaa keessan galmeessuuf iyyannoo haaraa uumaa.',
                        ti: 'ትካል ጥዕናኹም ንምምዝጋብ ሓድሽ መመልከቻ ፍጠሩ።',
                      ),
                      actionLabel: s.pick(
                        en: 'New application',
                        am: 'አዲስ ማመልከቻ',
                        om: 'Iyyannoo haaraa',
                        ti: 'ሓድሽ መመልከቻ',
                      ),
                      onAction: () => _openForm(),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(Space.s16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var index = 0;
                            index < _applications.length;
                            index++) ...[
                          if (index > 0) const SizedBox(height: Space.s12),
                          Builder(
                            builder: (context) {
                              final app = _applications[index];
                              final date = app.submittedAt ?? app.createdAt;
                              return StitchCard(
                      onTap: () => _openDetails(app),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(app.facilityName, style: t.titleSmall),
                          const SizedBox(height: Space.s4),
                          Text(
                            app.applicationReference,
                            style: t.labelMedium?.copyWith(
                              color: c.text2,
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            '${app.facilityType} · ${app.city}',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s4),
                          Row(
                            children: [
                              Flexible(
                                child: FacilityApplicationStatusText(
                                  status: app.status,
                                  lang: s.lang,
                                ),
                              ),
                              const SizedBox(width: Space.s8),
                              Text(
                                facilityApplicationDateLabel(date),
                                style: t.bodySmall?.copyWith(
                                  color: c.text3,
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s8,
            Space.s16,
            Space.s16,
          ),
          child: FilledButton.icon(
            onPressed: _loading ? null : () => _openForm(),
            icon: const Icon(Icons.add),
            label: Text(
              s.pick(
                en: 'New facility application',
                am: 'አዲስ ማመልከቻ',
                om: 'Iyyannoo dhaabbataa haaraa',
                ti: 'ሓድሽ መመልከቻ ትካል',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

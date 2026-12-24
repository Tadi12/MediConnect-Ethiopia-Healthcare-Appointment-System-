import 'package:material_ui/material_ui.dart';

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../schedules/data/doctor_management_api_client.dart';
import '../domain/discovery_models.dart';

/// Patient-facing doctor profile for one doctor at a facility.
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    super.key,
    required this.doctor,
    required this.facilityName,
    required this.onBook,
    this.api,
  });

  final DoctorSummary doctor;
  final String facilityName;
  final VoidCallback onBook;
  final DoctorManagementApiClient? api;

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  late final DoctorManagementApiClient _api;
  DoctorProfileDetail? _detail;
  String? _specialization;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? DoctorManagementApiClient();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.getDoctorProfile(doctorId: widget.doctor.doctorId),
        _api.listSpecializations().catchError(
          (_) => const <SpecializationItem>[],
          test: (_) => true,
        ),
      ]);
      final detail = results[0] as DoctorProfileDetail;
      final specializations = results[1] as List<SpecializationItem>;
      String? specialization;
      for (final item in specializations) {
        if (item.specializationId == detail.specializationId) {
          specialization = item.nameEn;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _specialization = specialization;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = errorMessageOf(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = appStringsOf(context);
    final isAm = s.isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Material(
      color: c.bg,
      child: MediConnectTealPage(
        header: MediConnectTealHeader(
          centerTitle: true,
          title: widget.doctor.fullName,
          onBack: () => Navigator.of(context).maybePop(),
        ),
        onRefresh: _load,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.s16,
                Space.s20,
                Space.s16,
                Space.s32,
              ),
              child: _buildBody(s, isAm, t, c),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(AppStrings s, bool isAm, TextTheme t, AppColors c) {
    if (_loading) {
      return const DetailSectionsSkeleton(sectionCount: 2);
    }
    final error = _error;
    if (error != null) {
      return StitchErrorState(
        title: isAm ? 'መገለጫውን መጫን አልተቻለም' : 'Could not load profile',
        message: error,
        retryLabel: isAm ? 'እንደገና ሞክር' : 'Try Again',
        icon: Icons.wifi_off_rounded,
        onRetry: _load,
      );
    }
    final detail = _detail!;
    final bio = detail.bio?.trim() ?? '';
    final license = detail.licenseNumber.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _DoctorAvatar(
                    name: detail.fullName,
                    url: detail.profilePictureUrl,
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(detail.fullName, style: t.titleLarge),
                        if (detail.qualification?.trim().isNotEmpty ??
                            false) ...[
                          const SizedBox(height: Space.s2),
                          Text(
                            detail.qualification!,
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                        ],
                        if (widget.facilityName.isNotEmpty) ...[
                          const SizedBox(height: Space.s4),
                          Text(
                            widget.facilityName,
                            style: t.bodySmall?.copyWith(color: c.brand),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s16),
              if (_specialization != null) ...[
                _InfoRow(
                  icon: Icons.local_hospital_outlined,
                  label: isAm ? 'ስፔሻሊቲ' : 'Specialty',
                  value: s.tService(_specialization!),
                ),
                const SizedBox(height: Space.s8),
              ],
              if (detail.yearsExperience > 0) ...[
                _InfoRow(
                  icon: Icons.workspace_premium_outlined,
                  label: isAm ? 'ልምድ' : 'Experience',
                  value: isAm
                      ? '${detail.yearsExperience} ዓመት'
                      : '${detail.yearsExperience} years',
                ),
                const SizedBox(height: Space.s8),
              ],
              _InfoRow(
                icon: Icons.payments_outlined,
                label: isAm ? 'የምክር ክፍያ' : 'Consultation fee',
                value: '${detail.consultationFeeEtb.toStringAsFixed(0)} ETB',
              ),
              if (detail.spokenLanguages.trim().isNotEmpty) ...[
                const SizedBox(height: Space.s8),
                _InfoRow(
                  icon: Icons.translate,
                  label: isAm ? 'ቋንቋዎች' : 'Languages',
                  value: detail.spokenLanguages,
                ),
              ],
              if (license.isNotEmpty) ...[
                const SizedBox(height: Space.s8),
                _InfoRow(
                  icon: Icons.badge_outlined,
                  label: isAm ? 'ፍቃድ ቁጥር' : 'License number',
                  value: license,
                ),
              ],
              if (bio.isNotEmpty) ...[
                const SizedBox(height: Space.s12),
                Text(isAm ? 'ስለ ዶክተሩ' : 'About', style: t.titleSmall),
                const SizedBox(height: Space.s4),
                Text(bio, style: t.bodyMedium?.copyWith(color: c.text2)),
              ],
            ],
          ),
        ),
        if (detail.schedules.isNotEmpty) ...[
          const SizedBox(height: Space.s16),
          _ScheduleCard(schedules: detail.schedules, isAm: isAm),
        ],
        const SizedBox(height: Space.s16),
        FilledButton(
          onPressed: widget.onBook,
          child: Text(isAm ? 'አሁን ይያዙ' : 'Book Now'),
        ),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.schedules, required this.isAm});

  final List<DoctorScheduleBlock> schedules;
  final bool isAm;

  static const _daysEn = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];
  static const _daysAm = ['እሁድ', 'ሰኞ', 'ማክሰኞ', 'ረቡዕ', 'ሐሙስ', 'ዓርብ', 'ቅዳሜ'];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final days = isAm ? _daysAm : _daysEn;
    final rows = <Widget>[];
    for (var day = 0; day < 7; day++) {
      final blocks = schedules.where((b) => b.dayOfWeek == day).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      if (blocks.isEmpty) continue;
      final hours = blocks
          .map((b) => '${b.startTime} - ${b.endTime}')
          .join(', ');
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: Space.s8),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                child: Text(
                  days[day],
                  style: t.bodyMedium?.copyWith(color: c.text1),
                ),
              ),
              Expanded(
                child: Text(
                  hours,
                  style: t.bodyMedium?.copyWith(
                    color: c.text2,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.schedule_outlined, size: 20, color: c.text2),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  isAm ? 'የስራ ሰዓት' : 'Working hours',
                  style: t.titleSmall,
                ),
              ),
            ],
          ),
          ...rows,
        ],
      ),
    );
  }
}

class _DoctorAvatar extends StatelessWidget {
  const _DoctorAvatar({required this.name, required this.url});

  final String name;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolved = ApiConfig.resolveAssetUrl(url);
    final fallback = StitchAvatar(name: name, size: 64);
    if (resolved.isEmpty) return fallback;

    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.full,
        border: Border.all(color: c.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        resolved,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: c.brand),
        const SizedBox(width: Space.s8),
        Expanded(
          child: Text(
            '$label: $value',
            style: t.bodyMedium?.copyWith(
              color: c.text2,
              fontFeatures: AppType.tabular,
            ),
          ),
        ),
      ],
    );
  }
}

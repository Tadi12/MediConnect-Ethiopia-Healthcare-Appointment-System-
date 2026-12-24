import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/discovery_models.dart';
import '../../../../core/utils/error_message.dart';

class SystemAdminFacilityDetailsScreen extends StatefulWidget {
  const SystemAdminFacilityDetailsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    this.initialFacility,
    this.client,
    this.baseUrl,
  });

  final String accessToken;
  final String facilityId;
  final FacilitySummary? initialFacility;
  final http.Client? client;
  final String? baseUrl;

  @override
  State<SystemAdminFacilityDetailsScreen> createState() =>
      _SystemAdminFacilityDetailsScreenState();
}

class _FacilityOverview {
  const _FacilityOverview({
    required this.facility,
    required this.activeDoctors,
    required this.activeDepartments,
    required this.receptionDesks,
    required this.monthlyVisits,
    required this.monthlyBookings,
    required this.approvalRate,
    required this.lastAudit,
    this.adminName,
    this.adminTitle,
    this.adminEmail,
  });

  final FacilitySummary facility;
  final int activeDoctors;
  final int activeDepartments;
  final int receptionDesks;
  final int monthlyVisits;
  final int monthlyBookings;
  final double approvalRate;
  final DateTime? lastAudit;
  final String? adminName;
  final String? adminTitle;
  final String? adminEmail;

  factory _FacilityOverview.fromJson(Map<String, dynamic> json) {
    final admin = json['facilityAdmin'] as Map<String, dynamic>?;
    return _FacilityOverview(
      facility: FacilitySummary.fromJson(json['facility'] as Map<String, dynamic>),
      activeDoctors: (json['activeDoctorCount'] as num?)?.toInt() ?? 0,
      activeDepartments: (json['activeDepartmentCount'] as num?)?.toInt() ?? 0,
      receptionDesks: (json['receptionDeskCount'] as num?)?.toInt() ?? 0,
      monthlyVisits: (json['monthlyVisits'] as num?)?.toInt() ?? 0,
      monthlyBookings: (json['monthlyBookings'] as num?)?.toInt() ?? 0,
      approvalRate: (json['approvalRatePct'] as num?)?.toDouble() ?? 0,
      lastAudit: json['lastPlatformAuditAt'] == null
          ? null
          : DateTime.tryParse(json['lastPlatformAuditAt'] as String),
      adminName: admin?['fullName'] as String?,
      adminTitle: admin?['title'] as String?,
      adminEmail: admin?['email'] as String?,
    );
  }
}

class _FacilityDepartment {
  const _FacilityDepartment({
    required this.name,
    required this.isActive,
    required this.doctorCount,
    required this.dailySlots,
  });

  final String name;
  final bool isActive;
  final int doctorCount;
  final int dailySlots;

  factory _FacilityDepartment.fromJson(Map<String, dynamic> json) =>
      _FacilityDepartment(
        name: json['name'] as String,
        isActive: json['isActive'] as bool? ?? true,
        doctorCount: (json['doctorCount'] as num?)?.toInt() ?? 0,
        dailySlots: (json['dailySlots'] as num?)?.toInt() ?? 0,
      );
}

class _SystemAdminFacilityDetailsScreenState
    extends State<SystemAdminFacilityDetailsScreen> {
  late final http.Client _ownedClient = http.Client();
  _FacilityOverview? _overview;
  List<_FacilityDepartment> _departments = const [];
  bool _loading = true;
  bool _busy = false;
  String? _message;
  bool _messageSuccess = false;

  http.Client get _client => widget.client ?? _ownedClient;
  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.client == null) _ownedClient.close();
    super.dispose();
  }

  Future<Map<String, dynamic>> _getJson(Uri uri) async {
    final response = await _client.get(uri, headers: {
      'Authorization': 'Bearer ${widget.accessToken}',
    });
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception((body['error'] as String?) ?? 'Could not load facility details.');
    }
    return body;
  }

  Future<void> _load({bool keepMessage = false}) async {
    setState(() {
      _loading = true;
      // A stale error from an earlier attempt must not survive a reload
      // that succeeds; success messages from actions are kept.
      if (!(keepMessage && _messageSuccess)) _message = null;
    });
    try {
      final overviewData = await _getJson(
        Uri.parse('$_base/admin/facilities/${widget.facilityId}/overview'),
      );
      final overview = _FacilityOverview.fromJson(overviewData);
      // The overview drives the whole screen; a departments failure must
      // not tear the page down into a full-screen error state.
      var departments = const <_FacilityDepartment>[];
      var departmentError = false;
      try {
        final departmentData = await _getJson(
          Uri.parse('$_base/facilities/${widget.facilityId}/departments'),
        );
        final items = (departmentData['items'] as List<dynamic>?) ?? const [];
        departments = items
            .whereType<Map<String, dynamic>>()
            .map(_FacilityDepartment.fromJson)
            .toList(growable: false);
      } catch (_) {
        departmentError = true;
      }
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _departments = departments;
        _loading = false;
        if (departmentError) {
          _message = 'Departments could not be loaded. Other details are current.';
          _messageSuccess = false;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = errorMessageOf(error);
        _messageSuccess = false;
      });
    }
  }

  Future<void> _patch(Uri uri, Map<String, dynamic> body, String success) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final response = await _client.patch(
        uri,
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception((data['error'] as String?) ?? 'Could not update facility.');
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = success;
        _messageSuccess = true;
      });
      await _load(keepMessage: true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = errorMessageOf(error);
        _messageSuccess = false;
      });
    }
  }

  Future<void> _setVerification(String status) => _patch(
        Uri.parse('$_base/admin/facilities/${widget.facilityId}/verify'),
        {'verificationStatus': status},
        status == 'SUSPENDED' ? 'Facility suspended.' : 'Facility verified.',
      );

  Future<void> _setActive(bool active) => _patch(
        Uri.parse('$_base/admin/facilities/${widget.facilityId}/active'),
        {'isActive': active},
        active ? 'Facility listing activated.' : 'Facility listing deactivated.',
      );

  Future<void> _assignAdmin() async {
    final formKey = GlobalKey<FormState>();
    final fullName = TextEditingController();
    final title = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    final password = TextEditingController();
    var submitting = false;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Assign facility administrator'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (error != null) ...[AuthFeedbackBanner(message: error!), const SizedBox(height: Space.s12)],
            TextFormField(controller: fullName, decoration: InputDecoration(labelText: appStringsOf(context).t('Full name')), validator: (value) => (value?.trim().length ?? 0) < 2 ? 'Enter a name.' : null),
            TextFormField(controller: title, decoration: InputDecoration(labelText: appStringsOf(context).t('Title / role'))),
            TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: appStringsOf(context).t('Email')), validator: (value) => value == null || !value.contains('@') ? 'Enter an email.' : null),
            TextFormField(controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: appStringsOf(context).t('Ethiopian phone')), validator: (value) => (value?.replaceAll(RegExp(r'\D'), '').length ?? 0) < 9 ? 'Enter a phone number.' : null),
            TextFormField(controller: password, obscureText: true, decoration: InputDecoration(labelText: appStringsOf(context).t('Temporary password')), validator: (value) => (value?.length ?? 0) < 8 ? 'Use at least 8 characters.' : null),
          ])),
        ),
        actions: [
          TextButton(onPressed: submitting ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
          FilledButton(
            onPressed: submitting ? null : () async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              setDialogState(() { submitting = true; error = null; });
              try {
                final response = await _client.post(
                  Uri.parse('$_base/admin/facilities/${widget.facilityId}/assign-admin'),
                  headers: {'Authorization': 'Bearer ${widget.accessToken}', 'Content-Type': 'application/json'},
                  body: jsonEncode({'fullName': fullName.text.trim(), 'title': title.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim(), 'password': password.text}),
                );
                final data = jsonDecode(response.body) as Map<String, dynamic>;
                if (response.statusCode < 200 || response.statusCode >= 300) throw Exception((data['error'] as String?) ?? 'Could not assign admin.');
                if (!dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                setState(() { _message = 'Facility administrator assigned.'; _messageSuccess = true; });
                await _load(keepMessage: true);
              } catch (e) {
                setDialogState(() { submitting = false; error = errorMessageOf(e); });
              }
            },
            child: submitting ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Assign admin'),
          ),
        ],
      )),
    );
    fullName.dispose();
    title.dispose();
    email.dispose();
    phone.dispose();
    password.dispose();
  }

  String _slotsLabel(int slots) =>
      slots > 0 ? '$slots estimated daily slots' : 'No daily schedule yet';

  String _locationText(FacilitySummary? facility) {
    final place = [
      facility?.subCity ?? '',
      facility?.city ?? '',
      facility?.region ?? '',
    ].where((part) => part.isNotEmpty).join(', ');
    final type = facility?.facilityType ?? '';
    return [place, type].where((part) => part.isNotEmpty).join(' · ');
  }

  String _dateText(DateTime? value) {
    if (value == null) return 'No audit recorded';
    final addis = value.toUtc().add(const Duration(hours: 3));
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[addis.month - 1]} ${addis.day.toString().padLeft(2, '0')}, ${addis.year}';
  }

  Widget _metric(BuildContext context, String label, String value, IconData icon, Color color) => Card(
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: Space.s12),
            Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontFeatures: AppType.tabular)),
            Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.colors.text2)),
          ]),
        ),
      );

  Widget _infoLine(BuildContext context, String label, String? value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 144, child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.colors.text2))),
          Expanded(child: Text(value?.trim().isNotEmpty == true ? value! : '—')),
        ]),
      );

  Widget _section(BuildContext context, String title, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(Space.s20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: Space.s12),
            child,
          ]),
        ),
      );

  Widget _departmentList(BuildContext context) {
    if (_departments.isEmpty) {
      return const StitchEmptyState(
        icon: Icons.domain_outlined,
        title: 'No departments added',
        subtitle: 'Departments and their booking schedules will appear here.',
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 720;
      if (!wide) {
        return Column(children: [
          for (final department in _departments)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(department.name),
              subtitle: Text('${department.doctorCount} doctors · ${_slotsLabel(department.dailySlots)}'),
              trailing: Icon(department.isActive ? Icons.check_circle_outline : Icons.pause_circle_outline, color: department.isActive ? context.colors.success : context.colors.text2),
            ),
        ]);
      }
      final bodyText = Theme.of(context).textTheme.bodyMedium;
      return Column(children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: Space.s8), child: Row(children: [
          const Expanded(flex: 5, child: Text('Department')),
          const Expanded(flex: 2, child: Text('Doctors')),
          const Expanded(flex: 3, child: Text('Daily slots')),
          const Expanded(flex: 2, child: Text('Status')),
        ])),
        for (final department in _departments)
          Padding(padding: const EdgeInsets.symmetric(vertical: Space.s12), child: Row(children: [
            Expanded(flex: 5, child: Text(department.name, style: bodyText)),
            Expanded(flex: 2, child: Text('${department.doctorCount}', style: bodyText?.copyWith(fontFeatures: AppType.tabular))),
            Expanded(flex: 3, child: Text(department.dailySlots > 0 ? '${department.dailySlots} slots' : 'Not scheduled', style: bodyText)),
            Expanded(flex: 2, child: Text(department.isActive ? 'Active' : 'Paused', style: bodyText?.copyWith(color: department.isActive ? context.colors.success : context.colors.text2))),
          ])),
      ]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final overview = _overview;
    final facility = overview?.facility ?? widget.initialFacility;
    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Facility Details',
            onBack: () => Navigator.maybePop(context),
            backTooltip: appStringsOf(context).t('Back to facilities'),
          ),
          onRefresh: _load,
          body: _loading && overview == null
              ? const Padding(
                  padding: EdgeInsets.all(Space.s20),
                  child: Column(
                    children: [
                      StitchSkeletonCard(height: 156),
                      SizedBox(height: Space.s16),
                      StitchSkeletonCard(height: 220),
                      SizedBox(height: Space.s16),
                      StitchSkeletonCard(height: 180),
                    ],
                  ),
                )
              : _message != null && overview == null
              ? Center(child: Padding(padding: const EdgeInsets.all(Space.s24), child: StitchErrorState(title: 'Could not load facility details', message: _message!, icon: Icons.wifi_off_rounded, retryLabel: 'Retry connection', onRetry: _load)))
              : LayoutBuilder(builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 980;
                  return Padding(
                    padding: const EdgeInsets.all(Space.s20),
                    child: Center(child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1220),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(facility?.name ?? 'Facility', style: t.headlineSmall),
                            const SizedBox(height: Space.s4),
                            Text(_locationText(facility), style: t.bodyMedium?.copyWith(color: c.text2)),
                            const SizedBox(height: Space.s12),
                            Wrap(spacing: Space.s8, runSpacing: Space.s8, children: [
                              _statusChip(context, facility?.verificationStatus ?? 'PENDING'),
                              if (facility != null) _statusChip(context, facility.isActive == true ? 'ACTIVE' : 'INACTIVE'),
                            ]),
                        ]),
                        if (_message != null) ...[const SizedBox(height: Space.s12), AuthFeedbackBanner(message: _message!, isSuccess: _messageSuccess)],
                        const SizedBox(height: Space.s20),
                        GridView.count(
                          crossAxisCount: constraints.maxWidth >= 900 ? 4 : constraints.maxWidth >= 600 ? 2 : 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: Space.s12,
                          crossAxisSpacing: Space.s12,
                          childAspectRatio: constraints.maxWidth >= 600 ? 1.9 : 1.35,
                          children: [
                            _metric(context, 'Active doctors', '${overview?.activeDoctors ?? 0}', Icons.medical_services_outlined, c.brand),
                            _metric(context, 'Reception desks', '${overview?.receptionDesks ?? 0}', Icons.qr_code_scanner_outlined, c.secondary),
                            _metric(context, 'Monthly visits', '${overview?.monthlyVisits ?? 0}', Icons.event_available_outlined, c.brandNavy),
                            _metric(context, 'Approval rate', '${(overview?.approvalRate ?? 0).toStringAsFixed(1)}%', Icons.task_alt_outlined, c.success),
                          ],
                        ),
                        const SizedBox(height: Space.s16),
                        if (wide)
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Expanded(flex: 7, child: _section(context, 'Departments', _departmentList(context))),
                            const SizedBox(width: Space.s16),
                            Expanded(flex: 5, child: Column(children: [
                              _section(context, 'Facility Information', Column(children: [
                                _infoLine(context, 'Facility ID', facility?.facilityId),
                                _infoLine(context, 'EFDA license', facility?.efdaLicenseNumber),
                                _infoLine(context, 'Facility type', facility?.facilityType),
                                _infoLine(context, 'Contact email', facility?.email),
                                _infoLine(context, 'Phone', facility?.phone),
                                _infoLine(context, 'Address', facility?.address),
                                _infoLine(context, 'Operating hours', facility?.operatingHours),
                              ])),
                              const SizedBox(height: Space.s16),
                              _section(context, 'Facility Administrator', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(overview?.adminName ?? 'No administrator assigned', style: t.titleSmall),
                                if (overview?.adminTitle?.isNotEmpty == true) Text(overview!.adminTitle!, style: t.bodySmall?.copyWith(color: c.text2)),
                                if (overview?.adminEmail?.isNotEmpty == true) Text(overview!.adminEmail!, style: t.bodySmall),
                              ])),
                            ])),
                          ])
                        else ...[
                          _section(context, 'Facility Information', Column(children: [
                            _infoLine(context, 'Facility ID', facility?.facilityId),
                            _infoLine(context, 'EFDA license', facility?.efdaLicenseNumber),
                            _infoLine(context, 'Facility type', facility?.facilityType),
                            _infoLine(context, 'Contact email', facility?.email),
                            _infoLine(context, 'Phone', facility?.phone),
                            _infoLine(context, 'Address', facility?.address),
                            _infoLine(context, 'Operating hours', facility?.operatingHours),
                          ])),
                          const SizedBox(height: Space.s12),
                          _section(context, 'Facility Administrator', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(overview?.adminName ?? 'No administrator assigned', style: t.titleSmall),
                            if (overview?.adminTitle?.isNotEmpty == true) Text(overview!.adminTitle!, style: t.bodySmall?.copyWith(color: c.text2)),
                            if (overview?.adminEmail?.isNotEmpty == true) Text(overview!.adminEmail!, style: t.bodySmall),
                          ])),
                          const SizedBox(height: Space.s12),
                          _section(context, 'Departments', _departmentList(context)),
                        ],
                        const SizedBox(height: Space.s16),
                        _section(context, 'Compliance & Audit', Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          _infoLine(context, 'EFDA accreditation', facility?.efdaLicenseNumber?.isNotEmpty == true ? 'License recorded · ${facility!.efdaLicenseNumber}' : 'No license number recorded'),
                          _infoLine(context, 'Active departments', '${overview?.activeDepartments ?? 0}'),
                          _infoLine(context, 'Monthly bookings', '${overview?.monthlyBookings ?? 0}'),
                          _infoLine(context, 'Last platform audit', _dateText(overview?.lastAudit)),
                        ])),
                        const SizedBox(height: Space.s16),
                        _section(context, 'Admin Actions', Wrap(spacing: Space.s8, runSpacing: Space.s8, children: [
                          OutlinedButton.icon(onPressed: _busy ? null : _assignAdmin, icon: const Icon(Icons.person_add_alt_1_outlined), label: const Text('Assign facility admin')),
                          if (facility?.verificationStatus == 'VERIFIED') OutlinedButton.icon(onPressed: _busy ? null : () => _setVerification('SUSPENDED'), icon: const Icon(Icons.block_outlined), label: const Text('Suspend facility')),
                          if (facility?.verificationStatus == 'PENDING' || facility?.verificationStatus == 'SUSPENDED' || facility?.verificationStatus == 'REJECTED') FilledButton.icon(onPressed: _busy ? null : () => _setVerification('VERIFIED'), icon: const Icon(Icons.verified_outlined), label: const Text('Verify facility')),
                          if (facility != null && facility.isActive != true) FilledButton.icon(onPressed: _busy ? null : () => _setActive(true), icon: const Icon(Icons.check_circle_outline), label: const Text('Activate listing')),
                          if (facility != null && facility.isActive == true) OutlinedButton.icon(onPressed: _busy ? null : () => _setActive(false), icon: const Icon(Icons.visibility_off_outlined), label: const Text('Deactivate listing')),
                        ])),
                      ]),
                    )),
                  );
                }),
        ),
      ),
    );
  }

  Widget _statusChip(BuildContext context, String status) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final active = status == 'VERIFIED' || status == 'ACTIVE';
    final suspended = status == 'SUSPENDED' || status == 'REJECTED';
    final dot = active ? c.success : suspended ? c.danger : c.warning;
    final label = status
        .toLowerCase()
        .split(' ')
        .map((part) => part.isEmpty
            ? part
            : '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: Space.s8, height: Space.s8, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
      const SizedBox(width: Space.s8),
      Text(label, style: t.labelMedium?.copyWith(color: c.text2)),
    ]);
  }
}

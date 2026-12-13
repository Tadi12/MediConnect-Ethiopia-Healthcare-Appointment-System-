import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/discovery_models.dart';
import 'register_facility_screen.dart';
import 'system_admin_facility_details_screen.dart';
import '../../../core/utils/error_message.dart';

class SystemAdminFacilitiesScreen extends StatefulWidget {
  const SystemAdminFacilitiesScreen({
    super.key,
    required this.accessToken,
    this.client,
    this.baseUrl,
  });

  final String accessToken;
  final http.Client? client;
  final String? baseUrl;

  @override
  State<SystemAdminFacilitiesScreen> createState() =>
      _SystemAdminFacilitiesScreenState();
}

class _SystemAdminFacilitiesScreenState
    extends State<SystemAdminFacilitiesScreen> {
  List<FacilitySummary> _facilities = const [];
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;
  final TextEditingController _searchController = TextEditingController();
  String _statusFilter = 'ALL';
  String? _regionFilter;
  String? _typeFilter;

  String get _base => widget.baseUrl ?? ApiConfig.baseUrl;
  late final http.Client _ownedClient = http.Client();
  http.Client get _http => widget.client ?? _ownedClient;

  @override
  void dispose() {
    _searchController.dispose();
    if (widget.client == null) _ownedClient.close();
    super.dispose();
  }

  String _status(FacilitySummary facility) =>
      (facility.verificationStatus ?? 'PENDING').toUpperCase();

  List<FacilitySummary> get _filteredFacilities {
    final query = _searchController.text.trim().toLowerCase();
    return _facilities
        .where((facility) {
          final matchesQuery =
              query.isEmpty ||
              [
                facility.name,
                facility.facilityId,
                facility.city,
                facility.region ?? '',
                facility.subCity ?? '',
                facility.facilityType,
              ].any((value) => value.toLowerCase().contains(query));
          final matchesStatus =
              _statusFilter == 'ALL' || _status(facility) == _statusFilter;
          final matchesRegion =
              _regionFilter == null || facility.region == _regionFilter;
          final matchesType =
              _typeFilter == null || facility.facilityType == _typeFilter;
          return matchesQuery && matchesStatus && matchesRegion && matchesType;
        })
        .toList(growable: false);
  }

  List<String> get _regions =>
      _facilities
          .map((facility) => facility.region)
          .whereType<String>()
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  List<String> get _facilityTypes =>
      _facilities
          .map((facility) => facility.facilityType)
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  int _countStatus(String status) =>
      _facilities.where((facility) => _status(facility) == status).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool keepFeedback = false}) async {
    setState(() {
      _loading = true;
      if (!keepFeedback) _feedback = null;
    });
    try {
      final res = await _http.get(
        Uri.parse('$_base/admin/facilities'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not load facilities.',
        );
      }
      final raw = (data['items'] as List<dynamic>?) ?? const [];
      if (!mounted) return;
      setState(() {
        _facilities = raw
            .whereType<Map<String, dynamic>>()
            .map(FacilitySummary.fromJson)
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _openRegisterFacilityWizard() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegisterFacilityScreen(
          accessToken: widget.accessToken,
          baseUrl: _base,
          client: widget.client,
        ),
      ),
    );
    if (!mounted || created != true) return;
    setState(() {
      _feedback = 'Facility registered and published.';
      _feedbackSuccess = true;
    });
    await _load(keepFeedback: true);
  }

  Future<void> _verify(String id, String status) async {
    try {
      final res = await _http.patch(
        Uri.parse('$_base/admin/facilities/$id/verify'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'verificationStatus': status}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception((data['error'] as String?) ?? 'Could not update.');
      }
      if (!mounted) return;
      setState(() {
        _feedback = 'Facility updated to $status.';
        _feedbackSuccess = true;
      });
      await _load(keepFeedback: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _setActive(String id, bool isActive) async {
    try {
      final res = await _http.patch(
        Uri.parse('$_base/admin/facilities/$id/active'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'isActive': isActive}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        throw Exception((data['error'] as String?) ?? 'Could not update.');
      }
      if (!mounted) return;
      setState(() {
        _feedback = isActive ? 'Facility activated.' : 'Facility deactivated.';
        _feedbackSuccess = true;
      });
      await _load(keepFeedback: true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    }
  }

  void _openAssignAdminSheet(FacilitySummary facility) {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool busy = false;
    String? err;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Assign admin · ${facility.name}', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  if (err != null) ...[
                    AuthFeedbackBanner(message: err!),
                    const SizedBox(height: Space.s8),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Ethiopian phone (+251... or 09...)',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password (min 8 chars)',
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() {
                              busy = true;
                              err = null;
                            });
                            try {
                              final res = await _http.post(
                                Uri.parse(
                                  '$_base/admin/facilities/${facility.facilityId}/assign-admin',
                                ),
                                headers: {
                                  'Content-Type': 'application/json',
                                  'Authorization':
                                      'Bearer ${widget.accessToken}',
                                },
                                body: jsonEncode({
                                  'fullName': nameCtrl.text.trim(),
                                  'email': emailCtrl.text.trim(),
                                  'phone': phoneCtrl.text.trim(),
                                  'password': passCtrl.text,
                                }),
                              );
                              if (res.statusCode < 200 ||
                                  res.statusCode >= 300) {
                                final d = jsonDecode(
                                  res.body,
                                ) as Map<String, dynamic>;
                                throw Exception(
                                  (d['error'] as String?) ??
                                      'Could not assign admin.',
                                );
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Assigned admin to ${facility.name}.';
                                _feedbackSuccess = true;
                              });
                            } catch (e) {
                              setSheetState(() {
                                busy = false;
                                err = errorMessageOf(e);
                              });
                            }
                          },
                    child: busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Assign admin'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openRegisterFacilitySheet() {
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'Private General Hospital');
    final regionCtrl = TextEditingController(text: 'Addis Ababa');
    final cityCtrl = TextEditingController(text: 'Addis Ababa');
    final addressCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final hoursCtrl = TextEditingController(text: 'Mon-Sat 08:00-17:00');
    final servicesCtrl = TextEditingController();
    final aboutCtrl = TextEditingController();
    final adminNameCtrl = TextEditingController();
    final adminEmailCtrl = TextEditingController();
    final adminPhoneCtrl = TextEditingController();
    final adminPassCtrl = TextEditingController();
    bool busy = false;
    String? err;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Register healthcare facility', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  if (err != null) ...[
                    AuthFeedbackBanner(message: err!),
                    const SizedBox(height: Space.s8),
                  ],
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Facility name',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: typeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Facility type',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: regionCtrl,
                    decoration: const InputDecoration(labelText: 'Region'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: cityCtrl,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: addressCtrl,
                    decoration: const InputDecoration(labelText: 'Address'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: phoneCtrl,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Facility email',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: hoursCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Operating hours',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: servicesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Healthcare services',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: aboutCtrl,
                    decoration: const InputDecoration(
                      labelText: 'About facility',
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  Text('Initial Facility Administrator', style: t.titleSmall),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Admin full name',
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminEmailCtrl,
                    decoration: const InputDecoration(labelText: 'Admin email'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminPhoneCtrl,
                    decoration: const InputDecoration(labelText: 'Admin phone'),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: adminPassCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Admin password',
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setSheetState(() {
                              busy = true;
                              err = null;
                            });
                            try {
                              final body = <String, dynamic>{
                                'name': nameCtrl.text.trim(),
                                'facilityType': typeCtrl.text.trim(),
                                'region': regionCtrl.text.trim(),
                                'city': cityCtrl.text.trim(),
                                'address': addressCtrl.text.trim(),
                                if (phoneCtrl.text.trim().isNotEmpty)
                                  'phone': phoneCtrl.text.trim(),
                                if (emailCtrl.text.trim().isNotEmpty)
                                  'email': emailCtrl.text.trim(),
                                if (hoursCtrl.text.trim().isNotEmpty)
                                  'operatingHours': hoursCtrl.text.trim(),
                                if (servicesCtrl.text.trim().isNotEmpty)
                                  'services': servicesCtrl.text.trim(),
                                if (aboutCtrl.text.trim().isNotEmpty)
                                  'about': aboutCtrl.text.trim(),
                                if (adminEmailCtrl.text.trim().isNotEmpty)
                                  'admin': {
                                    'fullName': adminNameCtrl.text.trim(),
                                    'email': adminEmailCtrl.text.trim(),
                                    'phone': adminPhoneCtrl.text.trim(),
                                    'password': adminPassCtrl.text,
                                  },
                              };
                              final res = await _http.post(
                                Uri.parse('$_base/facilities'),
                                headers: {
                                  'Content-Type': 'application/json',
                                  'Authorization':
                                      'Bearer ${widget.accessToken}',
                                },
                                body: jsonEncode(body),
                              );
                              if (res.statusCode < 200 ||
                                  res.statusCode >= 300) {
                                final d = jsonDecode(
                                  res.body,
                                ) as Map<String, dynamic>;
                                throw Exception(
                                  (d['error'] as String?) ??
                                      'Could not register facility.',
                                );
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Registered ${nameCtrl.text.trim()}.';
                                _feedbackSuccess = true;
                              });
                              _load();
                            } catch (e) {
                              setSheetState(() {
                                busy = false;
                                err = errorMessageOf(e);
                              });
                            }
                          },
                    child: busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Register facility'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openFacilityDetails(FacilitySummary facility) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SystemAdminFacilityDetailsScreen(
          accessToken: widget.accessToken,
          facilityId: facility.facilityId,
          initialFacility: facility,
          client: widget.client,
          baseUrl: _base,
        ),
      ),
    );
  }

  void _openFacilityDetailsDialog(FacilitySummary facility) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(facility.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              facility.facilityType,
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s16),
            _detailLine('Facility ID', facility.facilityId),
            _detailLine(
              'Location',
              [
                facility.subCity,
                facility.city,
                facility.region,
              ].whereType<String>().where((part) => part.isNotEmpty).join(', '),
            ),
            _detailLine('Doctors', '${facility.doctorCount ?? 0}'),
            _detailLine('Verification', _status(facility)),
            _detailLine(
              'Directory status',
              facility.isActive == true ? 'Active' : 'Inactive',
            ),
            if (facility.address.isNotEmpty)
              _detailLine('Address', facility.address),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 108,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: context.colors.text2),
          ),
        ),
        Expanded(child: Text(value.isEmpty ? '—' : value)),
      ],
    ),
  );

  Widget _statusBadge(FacilitySummary facility) {
    final status = _status(facility);
    final c = context.colors;
    final Color foreground;
    final Color background;
    switch (status) {
      case 'VERIFIED':
        foreground = c.success;
        background = c.successContainer;
      case 'SUSPENDED':
      case 'REJECTED':
        foreground = c.danger;
        background = c.errorContainer;
      default:
        foreground = c.warning;
        background = c.warningContainer;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s8,
        vertical: Space.s4,
      ),
      decoration: BoxDecoration(color: background, borderRadius: Radii.full),
      child: Text(
        status == 'VERIFIED'
            ? 'Verified'
            : status == 'SUSPENDED'
            ? 'Suspended'
            : status == 'REJECTED'
            ? 'Rejected'
            : 'Pending',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground),
      ),
    );
  }

  Widget _manageMenu(FacilitySummary facility) => PopupMenuButton<String>(
    tooltip: 'Manage ${facility.name}',
    onSelected: (action) {
      switch (action) {
        case 'verify':
          _verify(facility.facilityId, 'VERIFIED');
          break;
        case 'suspend':
          _verify(facility.facilityId, 'SUSPENDED');
          break;
        case 'activate':
          _setActive(facility.facilityId, true);
          break;
        case 'deactivate':
          _setActive(facility.facilityId, false);
          break;
        case 'admin':
          _openAssignAdminSheet(facility);
          break;
      }
    },
    itemBuilder: (context) => [
      if (_status(facility) != 'VERIFIED')
        const PopupMenuItem(value: 'verify', child: Text('Verify facility')),
      if (_status(facility) != 'SUSPENDED')
        const PopupMenuItem(value: 'suspend', child: Text('Suspend facility')),
      if (facility.isActive != true)
        const PopupMenuItem(value: 'activate', child: Text('Activate listing')),
      if (facility.isActive == true)
        const PopupMenuItem(
          value: 'deactivate',
          child: Text('Deactivate listing'),
        ),
      const PopupMenuItem(value: 'admin', child: Text('Assign facility admin')),
    ],
  );

  Widget _facilityCard(FacilitySummary facility) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: c.primaryContainer,
                    borderRadius: Radii.md,
                  ),
                  child: Icon(Icons.local_hospital_outlined, color: c.brand),
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(facility.name, style: t.titleMedium),
                      const SizedBox(height: Space.s4),
                      Text(
                        facility.facilityType,
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                _manageMenu(facility),
              ],
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _statusBadge(facility),
                Text(
                  facility.facilityId,
                  style: AppType.mono(context, color: c.text2),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Row(
              children: [
                Icon(Icons.location_on_outlined, size: 18, color: c.text2),
                const SizedBox(width: Space.s4),
                Expanded(
                  child: Text(
                    [facility.subCity, facility.city, facility.region]
                        .whereType<String>()
                        .where((part) => part.isNotEmpty)
                        .join(', '),
                    style: t.bodySmall,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Icon(Icons.medical_services_outlined, size: 18, color: c.text2),
                const SizedBox(width: Space.s4),
                Text('${facility.doctorCount ?? 0}', style: t.labelMedium),
              ],
            ),
            const SizedBox(height: Space.s12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _openFacilityDetails(facility),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('View details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _facilityTableRow(FacilitySummary facility) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.borderSubtle)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(facility.name, style: t.titleSmall),
                const SizedBox(height: Space.s2),
                Text(
                  facility.facilityType,
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              facility.facilityId,
              style: AppType.mono(context, color: c.text2),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              [
                facility.subCity,
                facility.city,
                facility.region,
              ].whereType<String>().where((part) => part.isNotEmpty).join(', '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(flex: 1, child: Text('${facility.doctorCount ?? 0}')),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _statusBadge(facility),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: 'View details',
                  onPressed: () => _openFacilityDetails(facility),
                  icon: const Icon(Icons.open_in_new, size: 18),
                ),
                if (_status(facility) == 'PENDING')
                  IconButton(
                    tooltip: 'Review and approve',
                    onPressed: () => _verify(facility.facilityId, 'VERIFIED'),
                    icon: const Icon(Icons.task_alt_outlined, size: 18),
                  ),
                _manageMenu(facility),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _directoryBuild(context);

  Widget _directoryBuild(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        final medium = constraints.maxWidth >= 600;
        final edge = medium ? Space.s24 : Space.s16;
        final filtered = _filteredFacilities;
        final statusTabs = <(String, String, int)>[
          ('ALL', 'All', _facilities.length),
          ('VERIFIED', 'Verified', _countStatus('VERIFIED')),
          ('PENDING', 'Pending approval', _countStatus('PENDING')),
          ('SUSPENDED', 'Suspended', _countStatus('SUSPENDED')),
        ];
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Healthcare Facilities', style: t.headlineSmall),
                      const SizedBox(height: Space.s4),
                      Text(
                        'Verify, monitor, and manage registered facilities across Ethiopia.',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                if (medium)
                  FilledButton.icon(
                    onPressed: _openRegisterFacilityWizard,
                    icon: const Icon(Icons.add_business_outlined),
                    label: const Text('Register facility'),
                  ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            if (!medium) ...[
              const SizedBox(height: Space.s12),
              FilledButton.icon(
                onPressed: _openRegisterFacilityWizard,
                icon: const Icon(Icons.add_business_outlined),
                label: const Text('Register facility'),
              ),
            ],
            if (_feedback != null) ...[
              const SizedBox(height: Space.s12),
              AuthFeedbackBanner(
                message: _feedback!,
                isSuccess: _feedbackSuccess,
              ),
            ],
            const SizedBox(height: Space.s20),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: medium ? 4 : 2,
                mainAxisSpacing: Space.s12,
                crossAxisSpacing: Space.s12,
                // Fixed, text-scaled cell height: aspect-ratio cells at
                // phone widths were shorter than the card content
                // (icon + value + label) and overflowed.
                mainAxisExtent: MediaQuery.of(context).textScaler.scale(104),
              ),
              children: [
                _summaryCard(
                  'Total facilities',
                  _facilities.length,
                  Icons.apartment_outlined,
                  c.brand,
                ),
                _summaryCard(
                  'Verified',
                  _countStatus('VERIFIED'),
                  Icons.verified_outlined,
                  c.success,
                ),
                _summaryCard(
                  'Pending approval',
                  _countStatus('PENDING'),
                  Icons.pending_actions_outlined,
                  c.warning,
                ),
                _summaryCard(
                  'Suspended',
                  _countStatus('SUSPENDED'),
                  Icons.block_outlined,
                  c.danger,
                ),
              ],
            ),
            const SizedBox(height: Space.s20),
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search facilities by name, ID, or location',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s12,
              runSpacing: Space.s12,
              children: [
                SizedBox(
                  width: medium ? 250 : constraints.maxWidth - edge * 2,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _regionFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Region'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All regions'),
                      ),
                      ..._regions.map(
                        (region) => DropdownMenuItem<String?>(
                          value: region,
                          child: Text(region),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _regionFilter = value),
                  ),
                ),
                SizedBox(
                  width: medium ? 280 : constraints.maxWidth - edge * 2,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _typeFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Facility type',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All facility types'),
                      ),
                      ..._facilityTypes.map(
                        (type) => DropdownMenuItem<String?>(
                          value: type,
                          child: Text(type, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (value) => setState(() => _typeFilter = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final (status, label, count) in statusTabs)
                  ChoiceChip(
                    label: Text('$label ($count)'),
                    selected: _statusFilter == status,
                    onSelected: (_) => setState(() => _statusFilter = status),
                  ),
              ],
            ),
            const SizedBox(height: Space.s12),
            if (_loading)
              const Column(
                children: [
                  StitchSkeletonCard(height: 132),
                  SizedBox(height: Space.s12),
                  StitchSkeletonCard(height: 132),
                  SizedBox(height: Space.s12),
                  StitchSkeletonCard(height: 132),
                ],
              )
            else if (filtered.isEmpty)
              StitchEmptyState(
                icon: _facilities.isEmpty
                    ? Icons.apartment_outlined
                    : Icons.search_off_outlined,
                title: _facilities.isEmpty
                    ? 'No facilities registered yet'
                    : 'No facilities match these filters',
                subtitle: _facilities.isEmpty
                    ? 'Register the first healthcare facility on the platform.'
                    : 'Clear or change your search filters to see facilities.',
                actionLabel: _facilities.isEmpty
                    ? 'Register facility'
                    : 'Clear filters',
                onAction: _facilities.isEmpty
                    ? _openRegisterFacilityWizard
                    : () => setState(() {
                        _searchController.clear();
                        _regionFilter = null;
                        _typeFilter = null;
                        _statusFilter = 'ALL';
                      }),
              )
            else if (!wide)
              for (final facility in filtered) _facilityCard(facility)
            else
              Card(
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Space.s16,
                        vertical: Space.s12,
                      ),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(12),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Expanded(flex: 5, child: Text('Facility')),
                          Expanded(flex: 3, child: Text('Facility ID')),
                          Expanded(flex: 4, child: Text('Location')),
                          Expanded(flex: 1, child: Text('Doctors')),
                          Expanded(flex: 2, child: Text('Status')),
                          Expanded(
                            flex: 3,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text('Actions'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final facility in filtered)
                      _facilityTableRow(facility),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _summaryCard(String label, int value, IconData icon, Color color) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(Space.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: Space.s8),
              Text(
                '$value',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(color: color, fontFeatures: AppType.tabular),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: context.colors.text2),
              ),
            ],
          ),
        ),
      );

  Widget _legacyDirectoryBuild(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Platform facilities', style: t.headlineSmall),
                      const SizedBox(height: Space.s2),
                      Text(
                        'System Administrator · Platform overview',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(Space.s12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: Radii.md,
                        border: Border.all(color: c.borderSubtle),
                      ),
                      child: Icon(
                        Icons.apartment_outlined,
                        size: 24,
                        color: c.brand,
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total healthcare facilities',
                            style: t.labelMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s2),
                          Text(
                            '${_facilities.length}',
                            style: t.headlineSmall?.copyWith(
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.s12),
            FilledButton.icon(
              onPressed: _openRegisterFacilitySheet,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Register facility & admin'),
            ),
            if (_feedback != null) ...[
              const SizedBox(height: Space.s12),
              AuthFeedbackBanner(
                message: _feedback!,
                isSuccess: _feedbackSuccess,
              ),
            ],
            const SizedBox(height: Space.s16),
            if (_loading)
              const Column(
                children: [
                  StitchSkeletonCard(height: 132),
                  SizedBox(height: Space.s12),
                  StitchSkeletonCard(height: 132),
                  SizedBox(height: Space.s12),
                  StitchSkeletonCard(height: 132),
                ],
              )
            else
              for (final f in _facilities)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.name, style: t.titleMedium),
                          const SizedBox(height: Space.s4),
                          Text(
                            '${f.facilityType} · ${f.city}',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s12),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              OutlinedButton(
                                onPressed: () =>
                                    _verify(f.facilityId, 'VERIFIED'),
                                child: const Text('Verify'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    _verify(f.facilityId, 'SUSPENDED'),
                                child: const Text('Suspend'),
                              ),
                              OutlinedButton(
                                onPressed: () => _setActive(f.facilityId, true),
                                child: const Text('Activate'),
                              ),
                              OutlinedButton(
                                onPressed: () =>
                                    _setActive(f.facilityId, false),
                                child: const Text('Deactivate'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _openAssignAdminSheet(f),
                                icon: const Icon(Icons.person_add_outlined),
                                label: const Text('Assign admin'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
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
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final http.Client? client;
  final String? baseUrl;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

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

  bool get _hasAttributeFilters => _regionFilter != null || _typeFilter != null;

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

  void _openFilters() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        String? sheetRegion = _regionFilter;
        String? sheetType = _typeFilter;
        void apply() {
          setState(() {
            _regionFilter = sheetRegion;
            _typeFilter = sheetType;
          });
          Navigator.of(context).pop();
        }

        return Padding(
          padding: EdgeInsets.only(
            left: Space.s16,
            right: Space.s16,
            top: Space.s16,
            bottom:
                MediaQuery.viewPaddingOf(context).bottom +
                MediaQuery.viewInsetsOf(context).bottom +
                Space.s16,
          ),
          child: StitchCard(
            child: StatefulBuilder(
              builder: (context, setSheetState) {
                final t = Theme.of(context).textTheme;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Filters', style: t.titleMedium)),
                        IconButton(
                          tooltip: appStringsOf(context).t('Close filters'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s16),
                    DropdownButtonFormField<String?>(
                      initialValue: sheetRegion,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: appStringsOf(context).t('Region')),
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
                      onChanged: (value) =>
                          setSheetState(() => sheetRegion = value),
                    ),
                    const SizedBox(height: Space.s12),
                    DropdownButtonFormField<String?>(
                      initialValue: sheetType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: appStringsOf(context).t('Facility type'),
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
                      onChanged: (value) =>
                          setSheetState(() => sheetType = value),
                    ),
                    const SizedBox(height: Space.s20),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              setState(() {
                                _regionFilter = null;
                                _typeFilter = null;
                              });
                              Navigator.of(context).pop();
                            },
                            child: const Text('Reset filters'),
                          ),
                        ),
                        const SizedBox(width: Space.s12),
                        Expanded(
                          child: FilledButton(
                            onPressed: apply,
                            child: const Text('Apply'),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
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
                    decoration: InputDecoration(labelText: appStringsOf(context).t('Full name')),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(labelText: appStringsOf(context).t('Email')),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Ethiopian phone (+251... or 09...)'),
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Password (min 8 chars)'),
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
    ).whenComplete(() {
      for (final controller in [nameCtrl, emailCtrl, phoneCtrl, passCtrl]) {
        controller.dispose();
      }
    });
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
                  tooltip: appStringsOf(context).t('View details'),
                  onPressed: () => _openFacilityDetails(facility),
                  icon: const Icon(Icons.open_in_new, size: 18),
                ),
                if (_status(facility) == 'PENDING')
                  IconButton(
                    tooltip: appStringsOf(context).t('Review and approve'),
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
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            title: 'Healthcare Facilities',
            subtitle:
                'Verify, monitor, and manage registered facilities across Ethiopia.',
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
          ),
          onRefresh: _load,
          body: Padding(
            padding: EdgeInsets.all(edge),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _openRegisterFacilityWizard,
                        icon: const Icon(Icons.add_business_outlined),
                        label: const Text('Register facility'),
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    StitchIconButton(
                      tooltip: appStringsOf(context).t('Refresh'),
                      onPressed: _load,
                      icon: Icons.refresh_outlined,
                      visualSize: 44,
                      iconSize: 20,
                    ),
                  ],
                ),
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
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search facilities by name, ID, or location',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: appStringsOf(context).t('Clear search'),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Tooltip(
                  message: 'Filters',
                  child: Material(
                    color: c.brand,
                    borderRadius: Radii.md,
                    child: InkWell(
                      onTap: _openFilters,
                      borderRadius: Radii.md,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Icon(
                              Icons.tune_outlined,
                              color: c.onBrand,
                              size: 20,
                            ),
                            if (_hasAttributeFilters)
                              Positioned(
                                top: Space.s8,
                                right: Space.s8,
                                child: Container(
                                  width: Space.s8,
                                  height: Space.s8,
                                  decoration: BoxDecoration(
                                    color: c.bg,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.brand,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < statusTabs.length; i++) ...[
                    if (i > 0) const SizedBox(width: Space.s8),
                    ChoiceChip(
                      label: Text('${statusTabs[i].$2} (${statusTabs[i].$3})'),
                      selected: _statusFilter == statusTabs[i].$1,
                      onSelected: (_) =>
                          setState(() => _statusFilter = statusTabs[i].$1),
                      selectedColor: c.brand,
                      backgroundColor: c.surface1,
                      showCheckmark: false,
                      shape: const StadiumBorder(),
                      side: BorderSide(
                        color: _statusFilter == statusTabs[i].$1
                            ? c.brand
                            : c.borderSubtle,
                      ),
                      labelStyle: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(
                            color: _statusFilter == statusTabs[i].$1
                                ? c.onBrand
                                : c.text1,
                          ),
                    ),
                  ],
                ],
              ),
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
                          top: Radius.circular(Radii.lgValue),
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
            ),
          ),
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
}

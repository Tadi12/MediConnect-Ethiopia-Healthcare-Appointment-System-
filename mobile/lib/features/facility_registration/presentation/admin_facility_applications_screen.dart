import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/error_message.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../data/facility_application_api_client.dart';
import '../domain/facility_application.dart';
import 'admin_facility_application_details_screen.dart';
import 'facility_application_widgets.dart';

class AdminFacilityApplicationsScreen extends StatefulWidget {
  const AdminFacilityApplicationsScreen({
    super.key,
    required this.accessToken,
    required this.gateway,
  });

  final String accessToken;
  final FacilityApplicationGateway gateway;

  @override
  State<AdminFacilityApplicationsScreen> createState() =>
      _AdminFacilityApplicationsScreenState();
}

class _AdminFacilityApplicationsScreenState
    extends State<AdminFacilityApplicationsScreen> {
  final _search = TextEditingController();
  FacilityApplicationStats _stats = const FacilityApplicationStats();
  List<FacilityApplication> _items = const [];
  int _total = 0;
  int _page = 1;
  FacilityApplicationStatus? _statusFilter;
  String _typeFilter = 'All';
  bool _loading = true;
  String? _error;

  static const _types = ['All', 'Hospital', 'Clinic'];

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _page = 1;
        _loading = true;
        _error = null;
      });
    }
    try {
      final filter = FacilityApplicationAdminFilter(
        q: _search.text.trim().isEmpty ? null : _search.text.trim(),
        status: _statusFilter,
        facilityType: _typeFilter == 'All' ? null : _typeFilter,
        page: _page,
        limit: 20,
      );
      final results = await Future.wait([
        widget.gateway.listForAdmin(
          accessToken: widget.accessToken,
          filter: filter,
        ),
        widget.gateway.getStats(accessToken: widget.accessToken),
      ]);
      final listResult = results[0] as FacilityApplicationListResult;
      final stats = results[1] as FacilityApplicationStats;
      if (!mounted) return;
      setState(() {
        _stats = stats;
        _total = listResult.total;
        _items = reset ? listResult.items : [..._items, ...listResult.items];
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

  Future<void> _openDetails(FacilityApplication application) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AdminFacilityApplicationDetailsScreen(
          accessToken: widget.accessToken,
          gateway: widget.gateway,
          applicationId: application.applicationId,
        ),
      ),
    );
    await _load(reset: true);
  }

  Widget _statCard(String label, int value, bool isAm) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return SizedBox(
      width: 150,
      child: StitchCard(
        padding: const EdgeInsets.all(Space.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: t.titleMedium?.copyWith(fontFeatures: AppType.tabular),
            ),
            const SizedBox(height: Space.s4),
            Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = AppStrings(settings.language).isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final statusOptions = <(String, FacilityApplicationStatus?)>[
      (isAm ? 'ሁሉም' : 'All', null),
      (isAm ? 'ገብተዋል' : 'Submitted', FacilityApplicationStatus.submitted),
      (isAm ? 'በግምገማ' : 'Under review', FacilityApplicationStatus.underReview),
      (
        isAm ? 'መረጃ ያስፈልጋል' : 'Info required',
        FacilityApplicationStatus.additionalInfoRequired,
      ),
      (isAm ? 'ጸድቀዋል' : 'Approved', FacilityApplicationStatus.approved),
      (isAm ? 'ውድቅ' : 'Rejected', FacilityApplicationStatus.rejected),
      (isAm ? 'ረቂቆች' : 'Drafts', FacilityApplicationStatus.draft),
    ];

    return Scaffold(
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              title: isAm ? 'የተቋም ማመልከቻዎች' : 'Facility applications',
              actions: [
                StitchIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: isAm ? 'አድስ' : 'Refresh',
                  onPressed: () => _load(reset: true),
                  onTeal: true,
                  visualSize: 40,
                  iconSize: 20,
                ),
              ],
            ),
            body: _loading && _items.isEmpty
                ? const StructuredListSkeleton(
                    itemCount: 4,
                    showFilterBar: true,
                    showLeadingAvatar: false,
                  )
                : _error != null && _items.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(Space.s24),
                    child: StitchErrorState(
                      title: isAm
                          ? 'ማመልከቻዎችን መጫን አልተቻለም'
                          : 'Could not load applications',
                      message: _error!,
                      retryLabel: isAm ? 'እንደገና ይሞክሩ' : 'Try again',
                      onRetry: () => _load(reset: true),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.all(Space.s16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s8,
                      children: [
                        _statCard(isAm ? 'ሙሉ' : 'Total', _stats.total, isAm),
                        _statCard(
                          isAm ? 'አዲስ' : 'New (7 days)',
                          _stats.newCount,
                          isAm,
                        ),
                        _statCard(
                          isAm ? 'በግምገማ' : 'Under review',
                          _stats.underReview,
                          isAm,
                        ),
                        _statCard(
                          isAm ? 'መረጃ ያስፈልጋል' : 'Info required',
                          _stats.infoRequired,
                          isAm,
                        ),
                        _statCard(
                          isAm ? 'ጸድቀዋል' : 'Approved',
                          _stats.approved,
                          isAm,
                        ),
                        _statCard(
                          isAm ? 'ውድቅ ተደርገዋል' : 'Rejected',
                          _stats.rejected,
                          isAm,
                        ),
                        _statCard(
                          isAm
                              ? 'ሰነዶች በመጠባበቅ'
                              : 'Documents awaiting verification',
                          _stats.pendingDocuments,
                          isAm,
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s16),
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _load(reset: true),
                      decoration: InputDecoration(
                        hintText: isAm ? 'በስም፣ ቁጥር፣ ፈቃድ ወይም ወኪል ይፈልጉ' : 'Search by name, reference, license, or representative',
                        prefixIcon: const Icon(Icons.search_outlined),
                        suffixIcon: IconButton(
                          tooltip: isAm ? 'ፈልግ' : 'Search',
                          onPressed: () => _load(reset: true),
                          icon: const Icon(Icons.arrow_forward_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _typeFilter,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: isAm ? 'አይነት' : 'Type',
                            ),
                            items: [
                              for (final type in _types)
                                DropdownMenuItem(
                                  value: type,
                                  child: Text(
                                    type == 'All'
                                        ? (isAm ? 'ሁሉም አይነት' : 'All types')
                                        : type,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() => _typeFilter = value);
                              _load(reset: true);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (label, status) in statusOptions)
                            Padding(
                              padding: const EdgeInsets.only(right: Space.s8),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: _statusFilter == status,
                                onSelected: (_) {
                                  setState(() => _statusFilter = status);
                                  _load(reset: true);
                                },
                                selectedColor: c.brand,
                                labelStyle: (_statusFilter == status
                                    ? t.labelMedium?.copyWith(color: c.onBrand)
                                    : t.labelMedium?.copyWith(color: c.text1)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    if (_items.isEmpty)
                      StitchEmptyState(
                        icon: Icons.inbox_outlined,
                        title: isAm ? 'ማመልከቻ የለም' : 'No applications found',
                        subtitle: isAm
                            ? 'የፍለጋ ቃልዎን ወይም ማጣሪያውን ይቀይሩ።'
                            : 'Try a different search or filter.',
                      )
                    else
                      for (var i = 0; i < _items.length; i++) ...[
                        StitchCard(
                          onTap: () => _openDetails(_items[i]),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(_items[i].facilityName, style: t.titleSmall),
                              const SizedBox(height: Space.s4),
                              Text(
                                _items[i].applicationReference,
                                style: t.labelMedium?.copyWith(
                                  color: c.text2,
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                '${_items[i].facilityType} · ${_items[i].region} · ${_items[i].city}',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                _items[i].representativeFullName ?? '',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                facilityApplicationVerificationProgress(
                                  _items[i],
                                  isAm,
                                ),
                                style: t.bodySmall?.copyWith(color: c.text3),
                              ),
                              const SizedBox(height: Space.s4),
                              Row(
                                children: [
                                  Flexible(
                                    child: FacilityApplicationStatusText(
                                      status: _items[i].status,
                                      isAm: isAm,
                                    ),
                                  ),
                                  const SizedBox(width: Space.s8),
                                  Text(
                                    facilityApplicationDateLabel(
                                      _items[i].submittedAt ??
                                          _items[i].createdAt,
                                    ),
                                    style: t.bodySmall?.copyWith(
                                      color: c.text3,
                                      fontFeatures: AppType.tabular,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (i < _items.length - 1)
                          const SizedBox(height: Space.s12),
                      ],
                    if (_items.length < _total) ...[
                      const SizedBox(height: Space.s12),
                      OutlinedButton(
                        onPressed: _loading
                            ? null
                            : () {
                                setState(() {
                                  _page += 1;
                                  _loading = true;
                                });
                                _load();
                              },
                        child: Text(isAm ? 'ተጨማሪ ጫን' : 'Load more'),
                      ),
                    ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

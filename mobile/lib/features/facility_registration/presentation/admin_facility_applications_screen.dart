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

  bool get _hasTypeFilter => _typeFilter != 'All';

  void _openFilters() {
    final s = AppStrings(
      context.read<AppSettingsCubit>().state.language,
    );
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        var sheetType = _typeFilter;
        void apply() {
          setState(() => _typeFilter = sheetType);
          Navigator.of(context).pop();
          _load(reset: true);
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
                        Expanded(child: Text(s.t('Filters'), style: t.titleMedium)),
                        IconButton(
                          tooltip: s.t('Close'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s16),
                    DropdownButtonFormField<String>(
                      initialValue: sheetType,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: s.pick(
                          en: 'Type',
                          am: 'አይነት',
                          om: 'Gosa',
                          ti: 'ዓይነት',
                        ),
                      ),
                      items: [
                        for (final type in _types)
                          DropdownMenuItem(
                            value: type,
                            child: Text(
                              type == 'All'
                                  ? s.pick(
                                      en: 'All types',
                                      am: 'ሁሉም አይነት',
                                      om: 'Gosa hunda',
                                      ti: 'ኩሎም ዓይነታት',
                                    )
                                  : type,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setSheetState(() => sheetType = value);
                      },
                    ),
                    const SizedBox(height: Space.s20),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () {
                              setState(() => _typeFilter = 'All');
                              Navigator.of(context).pop();
                              _load(reset: true);
                            },
                            child: Text(s.t('Reset filters')),
                          ),
                        ),
                        const SizedBox(width: Space.s12),
                        Expanded(child: FilledButton(onPressed: apply, child: Text(s.t('Apply')))),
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

  Widget _statCard(String label, int value, {double? width}) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return SizedBox(
      width: width,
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
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final statusOptions = <(String, FacilityApplicationStatus?)>[
      (s.t('All'), null),
      (
        s.pick(en: 'Submitted', am: 'ገብተዋል', om: 'Galmeeffaman', ti: 'ዝተላእኩ'),
        FacilityApplicationStatus.submitted,
      ),
      (
        s.pick(en: 'Under review', am: 'በግምገማ', om: 'Gamaaggama irra', ti: 'ኣብ ግምገማ'),
        FacilityApplicationStatus.underReview,
      ),
      (
        s.pick(en: 'Info required', am: 'መረጃ ያስፈልጋል', om: 'Odeeffannoo barbaachisa', ti: 'ሓበሬታ የድሊ'),
        FacilityApplicationStatus.additionalInfoRequired,
      ),
      (
        s.pick(en: 'Approved', am: 'ጸድቀዋል', om: 'Mirkanaa\'an', ti: 'ዝጸደቑ'),
        FacilityApplicationStatus.approved,
      ),
      (
        s.pick(en: 'Rejected', am: 'ውድቅ', om: 'Kufaman', ti: 'ዝተነጽጉ'),
        FacilityApplicationStatus.rejected,
      ),
      (
        s.pick(en: 'Drafts', am: 'ረቂቆች', om: 'Wixineewwan', ti: 'ረቂቓት'),
        FacilityApplicationStatus.draft,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              title: s.pick(
                en: 'Facility applications',
                am: 'የተቋም ማመልከቻዎች',
                om: 'Iyyannoowwan dhaabbataa',
                ti: 'መመልከቻታት ትካላት',
              ),
              actions: [
                StitchIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: s.t('Refresh'),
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
                      title: s.pick(
                        en: 'Could not load applications',
                        am: 'ማመልከቻዎችን መጫን አልተቻለም',
                        om: 'Iyyannoowwan fe\'uun hin danda\'amne',
                        ti: 'መመልከቻታት ምጽዓን ኣይተኻእለን',
                      ),
                      message: _error!,
                      retryLabel: s.t('Try again'),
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
                        _statCard(
                          s.pick(en: 'Total', am: 'ሙሉ', om: 'Waliigala', ti: 'ጠቕላላ'),
                          _stats.total,
                          width: 150,
                        ),
                        _statCard(
                          s.pick(en: 'New (7 days)', am: 'አዲስ', om: 'Haaraa (guyyaa 7)', ti: 'ሓድሽ (7 መዓልቲ)'),
                          _stats.newCount,
                          width: 150,
                        ),
                        _statCard(
                          s.pick(en: 'Under review', am: 'በግምገማ', om: 'Gamaaggama irra', ti: 'ኣብ ግምገማ'),
                          _stats.underReview,
                          width: 150,
                        ),
                        _statCard(
                          s.pick(en: 'Info required', am: 'መረጃ ያስፈልጋል', om: 'Odeeffannoo barbaachisa', ti: 'ሓበሬታ የድሊ'),
                          _stats.infoRequired,
                          width: 150,
                        ),
                        _statCard(
                          s.pick(en: 'Approved', am: 'ጸድቀዋል', om: 'Mirkanaa\'an', ti: 'ዝጸደቑ'),
                          _stats.approved,
                          width: 150,
                        ),
                        _statCard(
                          s.pick(en: 'Rejected', am: 'ውድቅ ተደርገዋል', om: 'Kufaman', ti: 'ዝተነጽጉ'),
                          _stats.rejected,
                          width: 150,
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s8),
                    _statCard(
                      s.pick(
                        en: 'Documents awaiting verification',
                        am: 'ሰነዶች በመጠባበቅ',
                        om: 'Sanadoota mirkaneessa eegan',
                        ti: 'ምርግጋጽ ዝጽበዩ ሰነዳት',
                      ),
                      _stats.pendingDocuments,
                    ),
                    const SizedBox(height: Space.s16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _search,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _load(reset: true),
                            decoration: InputDecoration(
                              hintText: s.pick(
                                en: 'Search by name, reference, license, or representative',
                                am: 'በስም፣ ቁጥር፣ ፈቃድ ወይም ወኪል ይፈልጉ',
                                om: 'Maqaa, wabii, hayyama ykn bakka bu\'aan barbaadi',
                                ti: 'ብስም፣ መወከሲ፣ ፍቓድ ወይ ወኪል ድለዩ',
                              ),
                              prefixIcon: const Icon(Icons.search_outlined),
                              suffixIcon: IconButton(
                                tooltip: s.t('Search'),
                                onPressed: () => _load(reset: true),
                                icon: const Icon(Icons.arrow_forward_outlined),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.s8),
                        Tooltip(
                          message: s.t('Filters'),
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
                                    if (_hasTypeFilter)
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
                                backgroundColor: c.surface1,
                                labelStyle: t.labelMedium?.copyWith(
                                  color: _statusFilter == status
                                      ? c.onBrand
                                      : c.text1,
                                ),
                                shape: const StadiumBorder(),
                                side: BorderSide(
                                  color: _statusFilter == status
                                      ? c.brand
                                      : c.borderSubtle,
                                ),
                                showCheckmark: false,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    if (_items.isEmpty)
                      StitchEmptyState(
                        icon: Icons.inbox_outlined,
                        title: s.pick(
                          en: 'No applications found',
                          am: 'ማመልከቻ የለም',
                          om: 'Iyyannoon hin argamne',
                          ti: 'መመልከቻ ኣይተረኽበን',
                        ),
                        subtitle: s.pick(
                          en: 'Try a different search or filter.',
                          am: 'የፍለጋ ቃልዎን ወይም ማጣሪያውን ይቀይሩ።',
                          om: 'Barbaacha ykn calaltuu biraa yaalaa.',
                          ti: 'ካልእ ምድላይ ወይ መጽረዪ ፈትኑ።',
                        ),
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
                                  s,
                                ),
                                style: t.bodySmall?.copyWith(color: c.text3),
                              ),
                              const SizedBox(height: Space.s4),
                              Row(
                                children: [
                                  Flexible(
                                    child: FacilityApplicationStatusText(
                                      status: _items[i].status,
                                      lang: s.lang,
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
                        child: Text(
                          s.pick(
                            en: 'Load more',
                            am: 'ተጨማሪ ጫን',
                            om: 'Dabalata fe\'i',
                            ti: 'ተወሳኺ ጽዓን',
                          ),
                        ),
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

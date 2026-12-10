import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/discovery_models.dart';
import 'discovery_bloc.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({
    super.key,
    required this.onSelectDoctor,
    this.enableMapTiles = true,
  });

  final void Function(FacilitySummary facility, DoctorSummary doctor)
      onSelectDoctor;
  final bool enableMapTiles;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _searchController = TextEditingController();
  final Set<String> _bookmarkedIds = {};
  FacilitySummary? _mapSelectedFacility;
  bool _showMap = false;
  bool _savedOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = settings.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<DiscoveryBloc>().state;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isAm ? 'የተረጋገጡ የጤና ተቋማት' : 'Verified healthcare facilities',
                    style: t.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: _savedOnly ? 'All facilities' : 'Saved bookmarks',
                  onPressed: () => setState(() => _savedOnly = !_savedOnly),
                  icon: Icon(
                    _savedOnly ? Icons.bookmark : Icons.bookmark_outline,
                  ),
                ),
                IconButton(
                  tooltip: _showMap ? 'List view' : 'Map view',
                  onPressed: () => setState(() => _showMap = !_showMap),
                  icon: Icon(
                    _showMap ? Icons.view_list_outlined : Icons.map_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) => context
                        .read<DiscoveryBloc>()
                        .add(DiscoveryLoadRequested(query: q)),
                    decoration: InputDecoration(
                      hintText: isAm
                          ? 'ሆስፒታል ወይም ከተማ ይፈልጉ'
                          : 'Search hospital, clinic, or city',
                      prefixIcon: const Icon(Icons.search_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: Space.s8),
                IconButton(
                  tooltip: isAm ? 'ፈልግ' : 'Search',
                  onPressed: () => context
                      .read<DiscoveryBloc>()
                      .add(DiscoveryLoadRequested(query: _searchController.text)),
                  icon: const Icon(Icons.arrow_forward_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.s16),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              child: _buildBody(context, state, isAm, t, c, constraints.maxWidth),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    DiscoveryState state,
    bool isAm,
    TextTheme t,
    AppColors c,
    double maxWidth,
  ) {
    if (state is DiscoveryLoading) {
      return const Padding(
        key: ValueKey('loading'),
        padding: EdgeInsets.symmetric(vertical: Space.s32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state is DiscoveryFailure) {
      return Column(
        key: const ValueKey('failure'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthFeedbackBanner(message: state.message),
          const SizedBox(height: Space.s12),
          OutlinedButton(
            onPressed: () => context
                .read<DiscoveryBloc>()
                .add(const DiscoveryLoadRequested()),
            child: Text(isAm ? 'ዳግም ሞክር' : 'Retry'),
          ),
        ],
      );
    }
    if (state is! DiscoveryLoaded) {
      return const SizedBox.shrink();
    }
    if (state.selectedFacility != null) {
      return _SelectedFacilityDoctors(
        key: ValueKey('doctors-${state.selectedFacility!.facilityId}'),
        facility: state.selectedFacility!,
        doctors: state.doctors,
        isAm: isAm,
        onBack: () => context
            .read<DiscoveryBloc>()
            .add(const DiscoveryLoadRequested()),
        onSelectDoctor: (doc) =>
            widget.onSelectDoctor(state.selectedFacility!, doc),
      );
    }

    final visibleFacilities = _savedOnly
        ? state.facilities
            .where((f) => _bookmarkedIds.contains(f.facilityId))
            .toList()
        : state.facilities;

    if (visibleFacilities.isEmpty) {
      return Card(
        key: const ValueKey('empty'),
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Text(
            _savedOnly
                ? (isAm
                    ? 'ምንም የተቀመጡ ተቋማት የሉም።'
                    : 'No saved facilities yet. Tap the bookmark icon on any facility to save it.')
                : (isAm
                    ? 'ምንም የተረጋገጡ ተቋማት አልተገኙም።'
                    : 'No verified facilities match your search.'),
            style: t.bodyMedium?.copyWith(color: c.text2),
          ),
        ),
      );
    }
    if (_showMap) {
      final selectedMapFac = _mapSelectedFacility ?? visibleFacilities.first;
      final isSelectedBookmarked =
          _bookmarkedIds.contains(selectedMapFac.facilityId);
      return Column(
        key: const ValueKey('map'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s12),
              child: AspectRatio(
                aspectRatio: maxWidth >= 600 ? 1.8 : 1.2,
                child: ClipRRect(
                  borderRadius: Radii.md,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(
                        selectedMapFac.latitude ?? 9.0205,
                        selectedMapFac.longitude ?? 38.7495,
                      ),
                      initialZoom: 12.5,
                    ),
                    children: [
                      if (widget.enableMapTiles)
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'et.mediconnect.mediconnect_mobile',
                        ),
                      MarkerLayer(
                        markers: visibleFacilities
                            .where((f) =>
                                f.latitude != null && f.longitude != null)
                            .map(
                              (f) {
                                final active = f.facilityId ==
                                    selectedMapFac.facilityId;
                                return Marker(
                                  point: LatLng(f.latitude!, f.longitude!),
                                  width: 48,
                                  height: 48,
                                  child: Semantics(
                                    label: f.name,
                                    button: true,
                                    selected: active,
                                    child: IconButton(
                                      tooltip: f.name,
                                      onPressed: () => setState(
                                        () => _mapSelectedFacility = f,
                                      ),
                                      icon: Icon(
                                        active
                                            ? Icons.location_on
                                            : Icons.location_on_outlined,
                                        color: active ? c.brand : c.text1,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s12),
          AnimatedSwitcher(
            duration: AppMotion.fast,
            switchInCurve: AppMotion.ease,
            switchOutCurve: AppMotion.ease,
            child: Card(
              key: ValueKey('map-preview-${selectedMapFac.facilityId}'),
              child: Padding(
                padding: const EdgeInsets.all(Space.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.verified_outlined,
                          size: 20,
                          color: c.brand,
                        ),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: Text(
                            selectedMapFac.name,
                            style: t.titleMedium,
                          ),
                        ),
                        Semantics(
                          label: isSelectedBookmarked
                              ? 'Remove bookmark'
                              : 'Save bookmark',
                          button: true,
                          child: IconButton(
                            tooltip: isSelectedBookmarked
                                ? 'Remove bookmark'
                                : 'Save bookmark',
                            onPressed: () => setState(() {
                              if (isSelectedBookmarked) {
                                _bookmarkedIds
                                    .remove(selectedMapFac.facilityId);
                              } else {
                                _bookmarkedIds.add(selectedMapFac.facilityId);
                              }
                            }),
                            icon: Icon(
                              isSelectedBookmarked
                                  ? Icons.bookmark
                                  : Icons.bookmark_outline,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      '${selectedMapFac.facilityType} · ${selectedMapFac.city}${selectedMapFac.subCity != null ? ', ${selectedMapFac.subCity}' : ''}',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s8),
                    Wrap(
                      spacing: Space.s12,
                      runSpacing: Space.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_outline, size: 20),
                            const SizedBox(width: Space.s4),
                            Text(
                              selectedMapFac.averageRating.toStringAsFixed(1),
                              style: t.bodySmall?.copyWith(
                                color: c.text3,
                                fontFeatures: AppType.tabular,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          selectedMapFac.approvalPolicy == 'AUTO_CONFIRM'
                              ? 'Instant confirm'
                              : 'Staff review',
                          style: t.bodySmall?.copyWith(color: c.text2),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    FilledButton(
                      onPressed: () => context
                          .read<DiscoveryBloc>()
                          .add(DiscoveryDoctorsRequested(
                              facility: selectedMapFac)),
                      child: Text(isAm ? 'ዶክተሮችን ይመልከቱ' : 'View doctors'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      key: ValueKey('list-${_savedOnly ? "saved" : "all"}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  isAm ? 'የተረጋገጡ ተቋማት' : 'Verified facilities',
                  style: t.titleSmall,
                ),
              ),
              Text(
                '${visibleFacilities.length}',
                style: t.bodySmall?.copyWith(
                  color: c.text3,
                  fontFeatures: AppType.tabular,
                ),
              ),
            ],
          ),
        ),
        for (final fac in visibleFacilities)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
            child: _FacilityCard(
              facility: fac,
              isBookmarked: _bookmarkedIds.contains(fac.facilityId),
              onTap: () => context
                  .read<DiscoveryBloc>()
                  .add(DiscoveryDoctorsRequested(facility: fac)),
              onToggleBookmark: () => setState(() {
                if (_bookmarkedIds.contains(fac.facilityId)) {
                  _bookmarkedIds.remove(fac.facilityId);
                } else {
                  _bookmarkedIds.add(fac.facilityId);
                }
              }),
            ),
          ),
      ],
    );
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.isBookmarked,
    required this.onTap,
    required this.onToggleBookmark,
  });

  final FacilitySummary facility;
  final bool isBookmarked;
  final VoidCallback onTap;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Card(
      child: InkWell(
        borderRadius: Radii.lg,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 20,
                    color: c.success,
                  ),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: Text(
                      facility.name,
                      style: t.titleMedium,
                    ),
                  ),
                  Semantics(
                    label: isBookmarked ? 'Remove bookmark' : 'Save bookmark',
                    button: true,
                    child: IconButton(
                      tooltip:
                          isBookmarked ? 'Remove bookmark' : 'Save bookmark',
                      onPressed: onToggleBookmark,
                      icon: Icon(
                        isBookmarked ? Icons.bookmark : Icons.bookmark_outline,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s4),
              Text(
                '${facility.facilityType} · ${facility.city}${facility.subCity != null ? ', ${facility.subCity}' : ''}',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
              const SizedBox(height: Space.s8),
              Wrap(
                spacing: Space.s12,
                runSpacing: Space.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_outline, size: 20),
                      const SizedBox(width: Space.s4),
                      Text(
                        facility.averageRating.toStringAsFixed(1),
                        style: t.bodySmall?.copyWith(
                          color: c.text3,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    facility.approvalPolicy == 'AUTO_CONFIRM'
                        ? 'Instant confirm'
                        : 'Staff review',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectedFacilityDoctors extends StatelessWidget {
  const _SelectedFacilityDoctors({
    super.key,
    required this.facility,
    required this.doctors,
    required this.isAm,
    required this.onBack,
    required this.onSelectDoctor,
  });

  final FacilitySummary facility;
  final List<DoctorSummary> doctors;
  final bool isAm;
  final VoidCallback onBack;
  final void Function(DoctorSummary) onSelectDoctor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_outlined),
          label: Text(isAm ? 'ወደ ተቋማት ተመለስ' : 'All facilities'),
        ),
        const SizedBox(height: Space.s16),
        Text(facility.name, style: t.titleLarge),
        const SizedBox(height: Space.s4),
        Text(facility.address, style: t.bodyMedium?.copyWith(color: c.text2)),
        const SizedBox(height: Space.s16),
        if (doctors.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Text(
                'No active doctors listed for this facility.',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
            ),
          )
        else
          ...doctors.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: Space.s12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(doc.fullName, style: t.titleMedium),
                      if (doc.qualification != null) ...[
                        const SizedBox(height: Space.s4),
                        Text(
                          doc.qualification!,
                          style: t.bodyMedium?.copyWith(color: c.text2),
                        ),
                      ],
                      const SizedBox(height: Space.s8),
                      Text(
                        '${doc.consultationFeeEtb.toStringAsFixed(0)} ETB · ${doc.spokenLanguages}',
                        style: t.bodySmall?.copyWith(
                          color: c.text3,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      FilledButton(
                        onPressed: () => onSelectDoctor(doc),
                        child: Text(isAm ? 'ቀጠሮ ይያዙ' : 'Select time slot'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

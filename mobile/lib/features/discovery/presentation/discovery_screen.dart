import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../booking/domain/booking_models.dart';
import '../../booking/presentation/booking_bloc.dart';
import '../domain/discovery_models.dart';
import 'discovery_bloc.dart';

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({
    super.key,
    required this.onSelectDoctor,
    this.onOpenBookings,
    this.enableMapTiles = true,
  });

  final void Function(FacilitySummary facility, DoctorSummary doctor)
      onSelectDoctor;
  final VoidCallback? onOpenBookings;
  final bool enableMapTiles;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _searchController = TextEditingController();
  final _cityController = TextEditingController();
  final Set<String> _bookmarkedIds = {};
  FacilitySummary? _mapSelectedFacility;
  bool _showMap = false;
  bool _savedOnly = false;
  String _typeFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  void _triggerSearch() {
    final q = [
      _searchController.text.trim(),
      _cityController.text.trim(),
    ].where((s) => s.isNotEmpty).join(' ');
    context.read<DiscoveryBloc>().add(DiscoveryLoadRequested(query: q));
  }

  String _greeting(bool isAm) {
    final hour = toEatTime(DateTime.now().toUtc()).hour;
    if (hour < 12) return isAm ? 'እንደምን አደሩ' : 'Good morning';
    if (hour < 17) return isAm ? 'እንደምን ዋሉ' : 'Good afternoon';
    return isAm ? 'እንደምን አመሹ' : 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = settings.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<DiscoveryBloc>().state;

    BookingState? bookingState;
    try {
      bookingState = context.watch<BookingBloc>().state;
    } catch (_) {}

    AppointmentItem? nextAppt;
    if (bookingState is BookingLoaded) {
      for (final item in bookingState.appointments) {
        if (item.status == 'Confirmed' ||
            item.status == 'Pending' ||
            item.status == 'Checked-In') {
          nextAppt = item;
          break;
        }
      }
    }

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
                      Text(
                        _greeting(isAm),
                        style: t.labelMedium?.copyWith(color: c.brand),
                      ),
                      const SizedBox(height: Space.s2),
                      Text(
                        isAm ? 'ተቋማትን ያስሱ' : 'Explore facilities',
                        style: t.headlineSmall,
                      ),
                      const SizedBox(height: Space.s2),
                      Text(
                        isAm
                            ? 'ሆስፒታሎች፣ ክሊኒኮች እና የጤና ጣቢያዎች'
                            : 'Hospitals, clinics and health centers',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                StitchIconButton(
                  tooltip: _savedOnly ? 'All facilities' : 'Saved bookmarks',
                  onPressed: () => setState(() => _savedOnly = !_savedOnly),
                  icon: _savedOnly ? Icons.bookmark : Icons.bookmark_outline,
                ),
                const SizedBox(width: Space.s8),
                StitchIconButton(
                  tooltip: _showMap ? 'List view' : 'Map view',
                  onPressed: () => setState(() => _showMap = !_showMap),
                  icon: _showMap ? Icons.view_list_outlined : Icons.map_outlined,
                ),
              ],
            ),
            if (nextAppt != null) ...[
              const SizedBox(height: Space.s12),
              StitchCard(
                onTap: widget.onOpenBookings,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            isAm ? 'ቀጣይ ቀጠሮ' : 'Next appointment',
                            style: t.labelMedium?.copyWith(color: c.text2),
                          ),
                        ),
                        StitchStatusBadge.forStatus(nextAppt.status),
                      ],
                    ),
                    const SizedBox(height: Space.s8),
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StitchMonoBadge(text: nextAppt.referenceCode),
                        Text(
                          '${nextAppt.appointmentDate} · ${nextAppt.startTime}',
                          style: t.bodyMedium?.copyWith(
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: Space.s12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final spec in const [
                    'Cardiology',
                    'Pediatrics',
                    'Internal Medicine',
                    'Dermatology',
                    'OB/GYN',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: Space.s8),
                      child: ActionChip(
                        avatar: Icon(
                          Icons.medical_services_outlined,
                          size: 16,
                          color: c.brand,
                        ),
                        label: Text(spec),
                        backgroundColor: c.surface1,
                        side: BorderSide(color: c.borderSubtle),
                        onPressed: () {
                          _searchController.text = spec;
                          _triggerSearch();
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: Space.s12),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _triggerSearch(),
              decoration: InputDecoration(
                hintText: isAm
                    ? 'ሆስፒታል ወይም አገልግሎት ይፈልጉ'
                    : 'Search hospital, clinic, or service',
                prefixIcon: const Icon(Icons.search_outlined),
                suffixIcon: IconButton(
                  tooltip: isAm ? 'ፈልግ' : 'Search',
                  onPressed: _triggerSearch,
                  icon: const Icon(Icons.arrow_forward_outlined),
                ),
              ),
            ),
            const SizedBox(height: Space.s8),
            TextField(
              controller: _cityController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _triggerSearch(),
              decoration: InputDecoration(
                hintText: isAm
                    ? 'ከተማ ወይም ክፍለ ከተማ (ለምሳሌ አዲስ አበባ)'
                    : 'City, sub-city, or area (e.g. Addis Ababa)',
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: Space.s12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final filter in const [
                    'All',
                    'Hospital',
                    'Clinic',
                    'Top rated',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: Space.s8),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: _typeFilter == filter,
                        onSelected: (_) => setState(() => _typeFilter = filter),
                        selectedColor: c.brand,
                        backgroundColor: c.surface1,
                        labelStyle: t.labelMedium?.copyWith(
                          color: _typeFilter == filter ? c.onBrand : c.text1,
                        ),
                        shape: const StadiumBorder(),
                        side: BorderSide(
                          color:
                              _typeFilter == filter ? c.brand : c.borderSubtle,
                        ),
                        showCheckmark: false,
                      ),
                    ),
                ],
              ),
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
      return const Column(
        key: ValueKey('loading'),
        children: [
          StitchSkeletonCard(),
          SizedBox(height: Space.s12),
          StitchSkeletonCard(),
        ],
      );
    }
    if (state is DiscoveryFailure) {
      return StitchErrorState(
        key: const ValueKey('failure'),
        title: isAm ? 'ተቋማትን መጫን አልተቻለም' : 'Unable to load facilities',
        message: state.message,
        retryLabel: isAm ? 'ዳግም ሞክር' : 'Retry',
        onRetry: () =>
            context.read<DiscoveryBloc>().add(const DiscoveryLoadRequested()),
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

    final filtered = state.facilities.where((f) {
      if (_savedOnly && !_bookmarkedIds.contains(f.facilityId)) {
        return false;
      }
      final cityFilter = _cityController.text.trim().toLowerCase();
      if (cityFilter.isNotEmpty) {
        final loc = '${f.city} ${f.subCity ?? ''}'.toLowerCase();
        if (!loc.contains(cityFilter)) return false;
      }
      if (_typeFilter == 'Hospital') {
        return f.facilityType.toUpperCase().contains('HOSPITAL');
      }
      if (_typeFilter == 'Clinic') {
        return f.facilityType.toUpperCase().contains('CLINIC');
      }
      if (_typeFilter == 'Top rated') {
        return f.averageRating >= 4.0;
      }
      return true;
    }).toList();
    final visibleFacilities = filtered;

    if (visibleFacilities.isEmpty) {
      return StitchEmptyState(
        key: const ValueKey('empty'),
        icon: Icons.local_hospital_outlined,
        actionLabel: _savedOnly ? 'Browse Facilities' : 'Reset Search Filters',
        onAction: () {
          setState(() {
            _savedOnly = false;
            _searchController.clear();
            _cityController.clear();
            _typeFilter = 'All';
          });
          _triggerSearch();
        },
        title: _savedOnly
            ? (isAm ? 'ምንም የተቀመጡ ተቋማት የሉም' : 'No saved facilities yet')
            : (isAm ? 'ምንም ተቋማት አልተገኙም' : 'No facilities found'),
        subtitle: _savedOnly
            ? (isAm
                ? 'ተቋምን ለማስቀመጥ የዕልባት ምልክቱን ይንኩ።'
                : 'Tap the bookmark icon on any facility to save it.')
            : (isAm
                ? 'የፍለጋ ቃልዎን ወይም ማጣሪያውን ይቀይሩ።'
                : 'Try clearing your search query or switching filters.'),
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
                  isAm
                      ? '${visibleFacilities.length} ተቋማት ተገኝተዋል'
                      : '${visibleFacilities.length} facilities found',
                  style: t.titleSmall,
                ),
              ),
              Text(
                isAm ? 'የተረጋገጡ' : 'Verified',
                style: t.bodySmall?.copyWith(color: c.text3),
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
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(Space.s12),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: Radii.md,
                      border: Border.all(color: c.borderSubtle),
                    ),
                    child: Icon(
                      Icons.local_hospital_outlined,
                      size: 22,
                      color: c.brand,
                    ),
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                facility.name,
                                style: t.titleMedium,
                              ),
                            ),
                            const SizedBox(width: Space.s8),
                            const Icon(Icons.star_outline, size: 16),
                            const SizedBox(width: Space.s2),
                            Text(
                              facility.averageRating.toStringAsFixed(1),
                              style: t.labelMedium?.copyWith(
                                fontFeatures: AppType.tabular,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 16,
                              color: c.text2,
                            ),
                            const SizedBox(width: Space.s4),
                            Expanded(
                              child: Text(
                                '${facility.city}${facility.subCity != null ? ', ${facility.subCity}' : ''}',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          '${facility.facilityType} · ${facility.approvalPolicy == 'AUTO_CONFIRM' ? 'Instant confirm' : 'Doctor review'}',
                          style: t.labelSmall?.copyWith(color: c.text3),
                        ),
                      ],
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
              const SizedBox(height: Space.s12),
              FilledButton(
                onPressed: onTap,
                child: const Text('View doctors'),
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
        StitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(facility.name, style: t.titleLarge),
                  ),
                  const SizedBox(width: Space.s8),
                  const StitchStatusBadge(
                    label: 'Verified',
                    tone: StitchBadgeTone.info,
                  ),
                ],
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
                      const Icon(Icons.star_outline, size: 16),
                      const SizedBox(width: Space.s4),
                      Text(
                        facility.averageRating.toStringAsFixed(1),
                        style: t.labelMedium?.copyWith(
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    facility.facilityType,
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                  Text(
                    facility.approvalPolicy == 'AUTO_CONFIRM'
                        ? 'Instant confirm'
                        : 'Doctor review',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                ],
              ),
              const SizedBox(height: Space.s8),
              Text(
                '${facility.city}${facility.subCity != null ? ', ${facility.subCity}' : ''} · ${facility.address}',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
              if (facility.operatingHours != null &&
                  facility.operatingHours!.isNotEmpty) ...[
                const SizedBox(height: Space.s4),
                Text(
                  'Hours: ${facility.operatingHours}',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
              if (facility.phone != null && facility.phone!.isNotEmpty) ...[
                const SizedBox(height: Space.s4),
                Text(
                  'Phone: ${facility.phone}',
                  style: t.bodySmall?.copyWith(
                    color: c.text2,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ],
              if (facility.services != null &&
                  facility.services!.isNotEmpty) ...[
                const SizedBox(height: Space.s8),
                Text(
                  'Services: ${facility.services}',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
              if (facility.about != null && facility.about!.isNotEmpty) ...[
                const SizedBox(height: Space.s8),
                Text(
                  facility.about!,
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Space.s16),
        if (doctors.isEmpty)
          StitchEmptyState(
            icon: Icons.medical_services_outlined,
            title: isAm ? 'ምንም ዶክተር አልተገኘም' : 'No doctors available',
            subtitle: 'No active doctors listed for this facility.',
          )
        else
          ...doctors.map(
            (doc) => Padding(
              padding: const EdgeInsets.only(bottom: Space.s12),
              child: StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (doc.profilePictureUrl != null &&
                            doc.profilePictureUrl!.isNotEmpty)
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: c.surface1,
                              borderRadius: Radii.full,
                              border: Border.all(color: c.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Image.network(
                              doc.profilePictureUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => StitchAvatar(
                                name: doc.fullName,
                                size: 48,
                              ),
                            ),
                          )
                        else
                          StitchAvatar(name: doc.fullName, size: 48),
                        const SizedBox(width: Space.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(doc.fullName, style: t.titleMedium),
                              if (doc.qualification != null &&
                                  doc.qualification!.isNotEmpty) ...[
                                const SizedBox(height: Space.s2),
                                Text(
                                  doc.qualification!,
                                  style: t.bodyMedium?.copyWith(color: c.text2),
                                ),
                              ],
                              const SizedBox(height: Space.s4),
                              Text(
                                '${doc.consultationFeeEtb.toStringAsFixed(0)} ETB · ${doc.spokenLanguages}',
                                style: t.bodySmall?.copyWith(
                                  color: c.text3,
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (doc.bio != null && doc.bio!.isNotEmpty) ...[
                      const SizedBox(height: Space.s8),
                      Text(
                        doc.bio!,
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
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
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/config/api_config.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/animation/animated_states.dart';
import '../../../design/animation/app_motion.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/high_contrast_settings_screen.dart';
import '../../auth/presentation/text_size_settings_screen.dart';
import '../../booking/domain/booking_models.dart';
import '../../booking/presentation/booking_bloc.dart';
import '../domain/discovery_models.dart';
import 'directions_screen.dart';
import 'discovery_bloc.dart';
import 'location_permission_screen.dart';
import 'safe_tile_layer.dart';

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
  bool _locationEnabled = false;
  bool _locationPanelVisible = false;
  String _typeFilter = 'All';

  /// Refreshed in [build]; read by navigation helpers invoked from event
  /// handlers, which must not perform inherited-widget lookups themselves.
  bool _reduceMotion = false;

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

  bool _readIsAm() {
    try {
      return context.read<AppSettingsCubit>().state.language == AppLanguage.am;
    } catch (_) {
      return false;
    }
  }

  Future<void> _requestLocation() async {
    final granted = await Navigator.of(context).push<bool>(
      AppPageTransition.route<bool>(
        reduceMotion: _reduceMotion,
        builder: (_) => const LocationPermissionScreen(),
      ),
    );
    if (!mounted || granted == null) return;
    setState(() {
      _locationEnabled = granted;
      _locationPanelVisible = !granted;
    });
    final isAm = _readIsAm();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          granted
              ? (isAm
                    ? 'የአካባቢ መዳረሻ በርቷል። ርቀቶች ከሆስፒታል መዝገቦች ይመጣሉ።'
                    : 'Location access on. Distances come from hospital records.')
              : (isAm
                    ? 'ያለ አካባቢ በመቀጠል ላይ። በከተማ ወይም በክልል ይፈልጉ።'
                    : 'Continuing without location. Search by city or region instead.'),
        ),
      ),
    );
  }

  void _selectCity(String city) {
    _cityController.text = city;
    setState(() => _locationPanelVisible = false);
    _triggerSearch();
  }

  void _openDirections(FacilitySummary facility) {
    Navigator.of(context).push(
      AppPageTransition.route<void>(
        reduceMotion: _reduceMotion,
        builder: (_) => DirectionsScreen(
          facility: facility,
          enableMapTiles: widget.enableMapTiles,
        ),
      ),
    );
  }

  void _openAccessibility(Widget screen) {
    Navigator.of(context).push(
      AppPageTransition.route<void>(
        reduceMotion: _reduceMotion,
        builder: (_) => screen,
      ),
    );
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
    _reduceMotion = appAnimationsDisabled(context);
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
            StaggeredEntrance(
              index: 0,
              child: Row(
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
                        FitText(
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
                    tooltip: _locationEnabled
                        ? (isAm ? 'የአካባቢ መዳረሻ በርቷል' : 'Location access on')
                        : (isAm
                              ? 'በአቅራቢያዬ ያሉ ሆስፒታሎችን ፈልግ'
                              : 'Find hospitals near me'),
                    onPressed: _requestLocation,
                    icon: _locationEnabled
                        ? Icons.my_location
                        : Icons.location_searching,
                  ),
                  const SizedBox(width: Space.s8),
                  StitchIconButton(
                    tooltip: _savedOnly ? 'All facilities' : 'Saved bookmarks',
                    onPressed: () => setState(() => _savedOnly = !_savedOnly),
                    icon: _savedOnly ? Icons.bookmark : Icons.bookmark_outline,
                  ),
                  const SizedBox(width: Space.s8),
                  StitchIconButton(
                    tooltip: _showMap ? 'List view' : 'Map view',
                    onPressed: () => setState(() => _showMap = !_showMap),
                    icon: _showMap
                        ? Icons.view_list_outlined
                        : Icons.map_outlined,
                  ),
                ],
              ),
            ),
            if (nextAppt != null) ...[
              const SizedBox(height: Space.s12),
              StaggeredEntrance(
                index: 1,
                child: StitchCard(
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
              ),
            ],
            const SizedBox(height: Space.s12),
            StaggeredEntrance(
              index: 2,
              child: SingleChildScrollView(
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
                          color: _typeFilter == filter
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
            if (_locationPanelVisible) ...[
              _LocationOffPanel(
                isAm: isAm,
                onCitySelected: _selectCity,
                onRetry: _requestLocation,
                onDismiss: () => setState(() => _locationPanelVisible = false),
              ),
              const SizedBox(height: Space.s16),
            ] else if (_locationEnabled) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: c.success),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: Text(
                      isAm
                          ? 'የአካባቢ መዳረሻ በርቷል። ርቀቶች ከሆስፒታል መዝገቦች ይመጣሉ፣ ከቀጥታ GPS አይደለም።'
                          : 'Location access on. Distances come from hospital '
                                'records, not a live GPS fix.',
                      style: t.bodySmall?.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s12),
            ],
            AnimatedSwitcher(
              duration: appMotionDuration(context, AppMotion.medium),
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              transitionBuilder: appFadeSlideTransition,
              child: _buildBody(
                context,
                state,
                isAm,
                t,
                c,
                constraints.maxWidth,
              ),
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
          SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
          SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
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
        enableMapTiles: widget.enableMapTiles,
        onBack: () =>
            context.read<DiscoveryBloc>().add(const DiscoveryLoadRequested()),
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
      return AnimatedEmptyState(
        key: const ValueKey('empty'),
        icon: Icons.local_hospital_outlined,
        asset: 'assets/lottie/empty_status.json',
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
      final mapped = visibleFacilities
          .where((f) => f.latitude != null && f.longitude != null)
          .toList();
      final selectedMapFac = visibleFacilities.firstWhere(
        (f) => f.facilityId == _mapSelectedFacility?.facilityId,
        orElse: () =>
            mapped.isNotEmpty ? mapped.first : visibleFacilities.first,
      );
      final isSelectedBookmarked = _bookmarkedIds.contains(
        selectedMapFac.facilityId,
      );
      return Column(
        key: const ValueKey('map'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isAm ? 'በአቅራቢያ ያሉ ሆስፒታሎች' : 'Nearby hospitals',
                  style: t.titleSmall,
                ),
              ),
              Text(
                '${visibleFacilities.length}',
                style: t.labelMedium?.copyWith(
                  color: c.text2,
                  fontFeatures: AppType.tabular,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              OutlinedButton.icon(
                onPressed: () =>
                    _openAccessibility(const HighContrastSettingsScreen()),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: const Icon(Icons.contrast, size: 18),
                label: Text(isAm ? 'ከፍተኛ ንፅፅር' : 'High contrast'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    _openAccessibility(const TextSizeSettingsScreen()),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                icon: const Icon(Icons.format_size, size: 18),
                label: Text(isAm ? 'ትልቅ ጽሑፍ' : 'Large text'),
              ),
            ],
          ),
          const SizedBox(height: Space.s12),
          if (mapped.isEmpty)
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.map_outlined, size: 20, color: c.text2),
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: Text(
                          isAm ? 'የካርታ አካባቢ የለም' : 'No mapped locations',
                          style: t.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    isAm
                        ? 'እነዚህ ሆስፒታሎች እስካሁን የካርታ መጋጠሚያዎች የላቸውም። አድራሻ፣ አገልግሎቶች እና ርቀትን ለማነፃፀር ዝርዝሩን ይጠቀሙ።'
                        : 'These hospitals do not have map coordinates yet. Use the '
                              'list to compare address, services, and distance.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s12),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _showMap = false),
                    icon: const Icon(Icons.view_list_outlined),
                    label: Text(
                      isAm ? 'ወደ ዝርዝር እይታ ቀይር' : 'Switch to list view',
                    ),
                  ),
                ],
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(Space.s12),
                child: AspectRatio(
                  aspectRatio: maxWidth >= 600 ? 1.8 : 1.2,
                  child: ClipRRect(
                    borderRadius: Radii.md,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (widget.enableMapTiles) MapTilesFallback(isAm: isAm),
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(
                              selectedMapFac.latitude ?? 9.0205,
                              selectedMapFac.longitude ?? 38.7495,
                            ),
                            initialZoom: 12.5,
                          ),
                          children: [
                            if (widget.enableMapTiles) const SafeMapTiles(),
                            MarkerLayer(
                              markers: mapped.map((f) {
                                final active =
                                    f.facilityId == selectedMapFac.facilityId;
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
                              }).toList(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (mapped.isNotEmpty) ...[
            const SizedBox(height: Space.s8),
            Text(
              isAm ? 'ምሳሌያዊ የካርታ ቅድመ እይታ። ሆስፒታልን ለማየት ምልክት ይንኩ።' : 'Illustrative map preview. Tap a marker to preview a hospital.',
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
          ],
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
                        Icon(Icons.verified_outlined, size: 20, color: c.brand),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: Text(
                            selectedMapFac.name,
                            style: t.titleMedium,
                          ),
                        ),
                        Semantics(
                          label: isSelectedBookmarked
                              ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                              : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                          button: true,
                          child: IconButton(
                            tooltip: isSelectedBookmarked
                                ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                                : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                            onPressed: () => setState(() {
                              if (isSelectedBookmarked) {
                                _bookmarkedIds.remove(
                                  selectedMapFac.facilityId,
                                );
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
                        if (selectedMapFac.distanceKm != null)
                          Text(
                            isAm
                                ? '${selectedMapFac.distanceKm!.toStringAsFixed(1)} ኪሜ ከመዝገብ'
                                : '${selectedMapFac.distanceKm!.toStringAsFixed(1)} km from record',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          ),
                        Text(
                          selectedMapFac.approvalPolicy == 'AUTO_CONFIRM'
                              ? (isAm ? 'ወዲያውኑ የተረጋገጠ' : 'Instant confirm')
                              : (isAm ? 'የሰራተኛ ግምገማ' : 'Staff review'),
                          style: t.bodySmall?.copyWith(color: c.text2),
                        ),
                      ],
                    ),
                    if (selectedMapFac.services != null &&
                        selectedMapFac.services!.isNotEmpty) ...[
                      const SizedBox(height: Space.s8),
                      Text(
                        '${isAm ? 'አገልግሎቶች' : 'Services'}: ${selectedMapFac.services}',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                    const SizedBox(height: Space.s12),
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s8,
                      children: [
                        FilledButton(
                          onPressed: () => context.read<DiscoveryBloc>().add(
                            DiscoveryDoctorsRequested(facility: selectedMapFac),
                          ),
                          child: Text(isAm ? 'ዶክተሮችን ይመልከቱ' : 'View details'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openDirections(selectedMapFac),
                          icon: const Icon(Icons.directions),
                          label: Text(isAm ? 'አቅጣጫዎች' : 'Directions'),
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
    }

    return Column(
      key: ValueKey('list-${_savedOnly ? "saved" : "all"}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isAm ? 'በአቅራቢያ ያሉ ሆስፒታሎች' : 'Nearby hospitals',
                      style: t.titleSmall,
                    ),
                  ),
                  Text(
                    isAm ? 'የተረጋገጡ' : 'Verified',
                    style: t.bodySmall?.copyWith(color: c.text3),
                  ),
                ],
              ),
              const SizedBox(height: Space.s4),
              Text(
                isAm
                    ? '${visibleFacilities.length} ተቋማት ተገኝተዋል · ለስክሪን አንባቢ ተስማሚ ዝርዝር እይታ'
                    : '${visibleFacilities.length} facilities found · '
                          'screen-reader-friendly list view',
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
          ),
        ),
        for (var i = 0; i < visibleFacilities.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
            child: StaggeredEntrance(
              index: i,
              child: _FacilityCard(
                facility: visibleFacilities[i],
                isBookmarked: _bookmarkedIds.contains(
                  visibleFacilities[i].facilityId,
                ),
                isAm: isAm,
                onTap: () => context.read<DiscoveryBloc>().add(
                  DiscoveryDoctorsRequested(facility: visibleFacilities[i]),
                ),
                onDirections: () => _openDirections(visibleFacilities[i]),
                onToggleBookmark: () => setState(() {
                  final id = visibleFacilities[i].facilityId;
                  if (_bookmarkedIds.contains(id)) {
                    _bookmarkedIds.remove(id);
                  } else {
                    _bookmarkedIds.add(id);
                  }
                }),
              ),
            ),
          ),
      ],
    );
  }
}

class _FacilityLogo extends StatelessWidget {
  const _FacilityLogo({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolved = ApiConfig.resolveAssetUrl(url);

    return Container(
      width: 48,
      height: 48,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: Radii.md,
        border: Border.all(color: c.borderSubtle),
      ),
      alignment: Alignment.center,
      child: resolved.isEmpty
          ? Icon(Icons.local_hospital_outlined, size: 24, color: c.brand)
          : Padding(
              padding: const EdgeInsets.all(Space.s4),
              child: Image.network(
                resolved,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.local_hospital_outlined,
                  size: 24,
                  color: c.brand,
                ),
              ),
            ),
    );
  }
}

class _FacilityCoverImage extends StatelessWidget {
  const _FacilityCoverImage({required this.url, this.height = 140});

  final String url;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final resolved = ApiConfig.resolveAssetUrl(url);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Image.network(
        resolved,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: c.surface2,
          alignment: Alignment.center,
          child: Icon(Icons.local_hospital_outlined, size: 32, color: c.text3),
        ),
      ),
    );
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.isBookmarked,
    required this.isAm,
    required this.onTap,
    required this.onDirections,
    required this.onToggleBookmark,
  });

  final FacilitySummary facility;
  final bool isBookmarked;
  final bool isAm;
  final VoidCallback onTap;
  final VoidCallback onDirections;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: Radii.lg,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (facility.coverImageUrl != null &&
                facility.coverImageUrl!.isNotEmpty)
              _FacilityCoverImage(url: facility.coverImageUrl!, height: 132),
            Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _FacilityLogo(url: facility.logoUrl),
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
                                    style: t.bodySmall?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Space.s4),
                            Text(
                              isAm
                                  ? '${facility.facilityType} · ${facility.approvalPolicy == 'AUTO_CONFIRM' ? 'ወዲያውኑ የተረጋገጠ' : 'የዶክተር ግምገማ'}'
                                  : '${facility.facilityType} · ${facility.approvalPolicy == 'AUTO_CONFIRM' ? 'Instant confirm' : 'Doctor review'}',
                              style: t.labelSmall?.copyWith(color: c.text3),
                            ),
                            if (facility.distanceKm != null) ...[
                              const SizedBox(height: Space.s4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.near_me_outlined,
                                    size: 16,
                                    color: c.text2,
                                  ),
                                  const SizedBox(width: Space.s4),
                                  Expanded(
                                    child: Text(
                                      isAm
                                          ? '${facility.distanceKm!.toStringAsFixed(1)} ኪሜ ርቀት · ከተቋሙ መዝገብ'
                                          : '${facility.distanceKm!.toStringAsFixed(1)} km '
                                                'away · from facility record',
                                      style: t.bodySmall?.copyWith(
                                        color: c.text2,
                                        fontFeatures: AppType.tabular,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (facility.services != null &&
                                facility.services!.isNotEmpty) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                '${isAm ? 'አገልግሎቶች' : 'Services'}: ${facility.services}',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Semantics(
                        label: isBookmarked
                            ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                            : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                        button: true,
                        child: IconButton(
                          tooltip: isBookmarked
                              ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                              : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                          onPressed: onToggleBookmark,
                          icon: Icon(
                            isBookmarked
                                ? Icons.bookmark
                                : Icons.bookmark_outline,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s12),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      FilledButton(
                        onPressed: onTap,
                        child: Text(isAm ? 'ዝርዝር ይመልከቱ' : 'View details'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onDirections,
                        icon: const Icon(Icons.directions),
                        label: Text(isAm ? 'አቅጣጫዎች' : 'Directions'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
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
    required this.enableMapTiles,
    required this.onBack,
    required this.onSelectDoctor,
  });

  final FacilitySummary facility;
  final List<DoctorSummary> doctors;
  final bool isAm;
  final bool enableMapTiles;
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
        if (facility.coverImageUrl != null &&
            facility.coverImageUrl!.isNotEmpty) ...[
          ClipRRect(
            borderRadius: Radii.lg,
            child: _FacilityCoverImage(
              url: facility.coverImageUrl!,
              height: 160,
            ),
          ),
          const SizedBox(height: Space.s12),
        ],
        StitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FacilityLogo(url: facility.logoUrl),
                  const SizedBox(width: Space.s12),
                  Expanded(child: Text(facility.name, style: t.titleLarge)),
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
                        ? (isAm ? 'ወዲያውኑ የተረጋገጠ' : 'Instant confirm')
                        : (isAm ? 'የዶክተር ግምገማ' : 'Doctor review'),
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
                  '${isAm ? 'አገልግሎቶች' : 'Services'}: ${facility.services}',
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
        _FacilityLocationCard(
          facility: facility,
          enableMapTiles: enableMapTiles,
          isAm: isAm,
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
                              errorBuilder: (_, _, _) =>
                                  StitchAvatar(name: doc.fullName, size: 48),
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

class _FacilityLocationCard extends StatelessWidget {
  const _FacilityLocationCard({
    required this.facility,
    required this.enableMapTiles,
    required this.isAm,
  });

  final FacilitySummary facility;
  final bool enableMapTiles;
  final bool isAm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final hasPoint = facility.latitude != null && facility.longitude != null;

    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 20, color: c.text2),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(isAm ? 'አካባቢ' : 'Location', style: t.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Text(
            '${facility.address}, ${facility.city}'
            '${facility.subCity != null ? ', ${facility.subCity}' : ''}',
            style: t.bodyMedium?.copyWith(color: c.text2),
          ),
          if (hasPoint) ...[
            const SizedBox(height: Space.s12),
            Semantics(
              label: isAm
                  ? '${facility.name} የሚያሳይ ካርታ'
                  : 'Map showing ${facility.name}',
              child: ClipRRect(
                borderRadius: Radii.md,
                child: SizedBox(
                  height: 160,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (enableMapTiles) MapTilesFallback(isAm: isAm),
                      FlutterMap(
                        options: MapOptions(
                          initialCenter: LatLng(
                            facility.latitude!,
                            facility.longitude!,
                          ),
                          initialZoom: 14,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          if (enableMapTiles) const SafeMapTiles(),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(
                                  facility.latitude!,
                                  facility.longitude!,
                                ),
                                width: 48,
                                height: 48,
                                child: ExcludeSemantics(
                                  child: Icon(
                                    Icons.location_on,
                                    size: 40,
                                    color: c.brand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: Space.s12),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DirectionsScreen(
                  facility: facility,
                  enableMapTiles: enableMapTiles,
                ),
              ),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.directions),
            label: Text(isAm ? 'አቅጣጫ ያግኙ' : 'Get directions'),
          ),
        ],
      ),
    );
  }
}

class _LocationOffPanel extends StatelessWidget {
  const _LocationOffPanel({
    required this.isAm,
    required this.onCitySelected,
    required this.onRetry,
    required this.onDismiss,
  });

  final bool isAm;
  final ValueChanged<String> onCitySelected;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.location_off, size: 20, color: c.text2),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Text(
                  isAm ? 'የአካባቢ መዳረሻ ጠፍቷል' : 'Location access off',
                  style: t.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          Text(
            isAm
                ? 'የአቅራቢያ ሆስፒታል ፍለጋ የአሁኑን አካባቢዎን መጠቀም አይችልም። ከታች በከተማ ወይም በክልል መፈለግ ይችላሉ፣ ወይም የአካባቢ መዳረሻን እንደገና ይስጡ።'
                : 'Nearby hospital search cannot use your current location. You can '
                      'still search hospitals by city or region below, or grant '
                      'location access again.',
            style: t.bodyMedium?.copyWith(color: c.text2),
          ),
          const SizedBox(height: Space.s12),
          Text(
            isAm ? 'በከተማ ወይም በክልል ፈልግ' : 'Search by city or region',
            style: t.labelLarge?.copyWith(color: c.text2),
          ),
          const SizedBox(height: Space.s8),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              for (final city in const ['Addis Ababa', 'Hawassa', 'Bahir Dar'])
                OutlinedButton(
                  onPressed: () => onCitySelected(city),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  child: Text(city),
                ),
            ],
          ),
          const SizedBox(height: Space.s12),
          FilledButton.icon(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.my_location),
            label: Text(
              isAm ? 'ፈቃዱን እንደገና ስጥ' : 'Try granting permission again',
            ),
          ),
          const SizedBox(height: Space.s4),
          TextButton(
            onPressed: onDismiss,
            child: Text(isAm ? 'ያለ አካባቢ ቀጥል' : 'Continue without location'),
          ),
        ],
      ),
    );
  }
}

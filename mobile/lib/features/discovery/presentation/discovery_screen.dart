import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/config/api_config.dart';
import '../../../core/services/app_services.dart';
import '../../../core/services/voice_input_service.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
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
    this.patientName,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final void Function(FacilitySummary facility, DoctorSummary doctor)
  onSelectDoctor;
  final VoidCallback? onOpenBookings;
  final bool enableMapTiles;
  final String? patientName;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _searchController = TextEditingController();
  final Set<String> _bookmarkedIds = {};
  FacilitySummary? _mapSelectedFacility;
  bool _showMap = false;
  bool _savedOnly = false;
  bool _locationEnabled = false;
  bool _locationPanelVisible = false;
  String _typeFilter = 'All';
  String? _specialtyFilter;
  bool _listeningVoiceSearch = false;
  VoiceInputService? _voiceInput;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voiceInput = AppServices.maybeOf(context)?.voiceInput;
  }

  @override
  void dispose() {
    if (_listeningVoiceSearch) {
      _voiceInput?.cancel();
    }
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceSearch(AppSettingsState settings) async {
    final service = _voiceInput;
    if (service == null) return;
    final isAm = settings.language == AppLanguage.am;
    if (_listeningVoiceSearch) {
      await service.stop();
      if (mounted) setState(() => _listeningVoiceSearch = false);
      return;
    }
    setState(() => _listeningVoiceSearch = true);
    final localeId =
        settings.voiceLanguage == AppLanguage.am ? 'am_ET' : 'en_US';
    final ready = await service.initialize(localeId: localeId);
    if (!mounted) return;
    if (!ready) {
      setState(() => _listeningVoiceSearch = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAm
                ? 'ማይክራፎን አይገኝም። የማይክራፎን ፈቃድ ይስጡ።'
                : 'Microphone unavailable. Grant microphone access in settings.',
          ),
        ),
      );
      return;
    }
    await service.listen(
      onPartial: (text) {
        if (!mounted || !_listeningVoiceSearch) return;
        final q = text.trim();
        if (q.isEmpty) return;
        setState(() {
          _searchController.text = q;
        });
      },
      onFinal: (text) {
        if (!mounted) return;
        final q = text.trim();
        setState(() {
          if (q.isNotEmpty) _searchController.text = q;
          _listeningVoiceSearch = false;
        });
        if (q.isNotEmpty) _triggerSearch();
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _listeningVoiceSearch = false);
      },
      onDone: () {
        if (!mounted) return;
        if (_listeningVoiceSearch) {
          setState(() => _listeningVoiceSearch = false);
          if (_searchController.text.trim().isNotEmpty) {
            _triggerSearch();
          }
        }
      },
    );
  }

  void _triggerSearch() {
    context.read<DiscoveryBloc>().add(
      DiscoveryLoadRequested(query: _searchController.text.trim()),
    );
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
      MaterialPageRoute<bool>(builder: (_) => const LocationPermissionScreen()),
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
    _searchController.text = city;
    setState(() => _locationPanelVisible = false);
    _triggerSearch();
  }

  void _openDirections(FacilitySummary facility) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DirectionsScreen(
          facility: facility,
          enableMapTiles: widget.enableMapTiles,
        ),
      ),
    );
  }

  void _openFilters() {
    final isAm = context.read<AppSettingsCubit>().state.language == AppLanguage.am;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final t = Theme.of(context).textTheme;

        final specialties = const [
          'Cardiology',
          'Pediatrics',
          'Internal Medicine',
          'Dermatology',
          'OB/GYN',
        ];
        return Padding(
          padding: EdgeInsets.only(
            left: Space.s16,
            right: Space.s16,
            bottom:
                MediaQuery.viewPaddingOf(context).bottom +
                MediaQuery.viewInsetsOf(context).bottom +
                Space.s16,
            top: Space.s16,
          ),
          child: StitchCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isAm ? 'ትርፉ' : 'Filters',
                        style: t.titleMedium,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s16),
                _FilterSection(
                  title: isAm ? 'ባህላዊ ብዛት' : 'Specialty',
                  chips: specialties,
                  selected: _specialtyFilter,
                  onSelected: (v) => setState(() =>
                      _specialtyFilter = _specialtyFilter == v ? null : v),
                  isAm: isAm,
                ),
                const SizedBox(height: Space.s20),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () {
                          setState(() {
                            _typeFilter = 'All';
                            _specialtyFilter = null;
                            _searchController.clear();
                          });
                          Navigator.of(context).pop();
                          _triggerSearch();
                        },
                        child: Text(isAm ? 'ዝቅተኛ ዝርዝር' : 'Reset filters'),
                      ),
                    ),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          if (_specialtyFilter != null &&
                              _specialtyFilter!.isNotEmpty) {
                            _searchController.text = _specialtyFilter!;
                          } else {
                            _searchController.clear();
                          }
                          Navigator.of(context).pop();
                          _triggerSearch();
                        },
                        child: Text(isAm ? 'ጎብኝ' : 'Apply'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMapFacilityBottomSheet(FacilitySummary facility) {
    final isAm = context.read<AppSettingsCubit>().state.language == AppLanguage.am;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final t = Theme.of(sheetContext).textTheme;
        final c = sheetContext.colors;
        final isBookmarked = _bookmarkedIds.contains(facility.facilityId);
        return Padding(
          padding: EdgeInsets.only(
            left: Space.s16,
            right: Space.s16,
            bottom:
                MediaQuery.viewPaddingOf(sheetContext).bottom +
                MediaQuery.viewInsetsOf(sheetContext).bottom +
                Space.s16,
            top: Space.s16,
          ),
          child: StitchCard(
            child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(facility.name, style: t.titleMedium),
                  ),
                  IconButton(
                    tooltip: isBookmarked
                        ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                        : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                    onPressed: () {
                      setState(() {
                        if (isBookmarked) {
                          _bookmarkedIds.remove(facility.facilityId);
                        } else {
                          _bookmarkedIds.add(facility.facilityId);
                        }
                      });
                      Navigator.of(sheetContext).pop();
                      _showMapFacilityBottomSheet(facility);
                    },
                    icon: Icon(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_outline,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s4),
              Text(
                '${facility.facilityType} · ${facility.city}${facility.subCity != null ? ', ${facility.subCity}' : ''}',
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
              const SizedBox(height: Space.s8),
              Wrap(
                spacing: Space.s12,
                runSpacing: Space.s4,
                children: [
                  if (facility.approvalPolicy != 'AUTO_CONFIRM')
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_outline, size: 16),
                        const SizedBox(width: Space.s4),
                        Text(
                          facility.averageRating.toStringAsFixed(1),
                          style: t.labelMedium?.copyWith(
                            color: c.text2,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                    ),
                  if (facility.distanceKm != null)
                    Text(
                      isAm
                          ? '${facility.distanceKm!.toStringAsFixed(1)} ኪሜ ከመዝገብ'
                          : '${facility.distanceKm!.toStringAsFixed(1)} km from record',
                      style: t.bodySmall?.copyWith(color: c.text2),
                    ),
                  Text(
                    facility.approvalPolicy == 'AUTO_CONFIRM'
                        ? (isAm ? 'ወዲያውኑ የተረጋገጠ' : 'Instant confirm')
                        : (isAm ? 'የመቀበያ ክፍል ግምገማ' : 'Reception review'),
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                ],
              ),
              if (facility.services != null && facility.services!.isNotEmpty) ...[
                const SizedBox(height: Space.s8),
                Text(
                  '${isAm ? 'አገልግሎቶች' : 'Services'}: ${facility.services}',
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
              const SizedBox(height: Space.s16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.read<DiscoveryBloc>().add(
                          DiscoveryDoctorsRequested(facility: facility),
                        );
                      },
                      child: Text(isAm ? 'ቀጠሮ ይያዙ' : 'Book appointment'),
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _openDirections(facility);
                    },
                    icon: const Icon(Icons.directions),
                    label: Text(isAm ? 'አቅጣጫዎች' : 'Directions'),
                  ),
                ],
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  String _greeting(AppStrings s) {
    final hour = toEatTime(DateTime.now().toUtc()).hour;
    if (hour < 12) return s.t('Good morning');
    if (hour < 17) return s.t('Good afternoon');
    return s.t('Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final isAm = s.isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<DiscoveryBloc>().state;
    final patientName = widget.patientName?.trim() ?? '';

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

    final greetingText = patientName.isNotEmpty
        ? (isAm ? '${_greeting(s)}፣ $patientName' : '${_greeting(s)}, $patientName')
        : _greeting(s);

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            greeting: greetingText,
            title: s.t('Explore facilities'),
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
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
                onTeal: true,
                visualSize: 38,
                iconSize: 18,
              ),
              StitchIconButton(
                tooltip: _savedOnly
                    ? s.t('All facilities')
                    : s.t('Saved bookmarks'),
                onPressed: () => setState(() => _savedOnly = !_savedOnly),
                icon: _savedOnly ? Icons.bookmark : Icons.bookmark_outline,
                onTeal: true,
                visualSize: 38,
                iconSize: 18,
              ),
              StitchIconButton(
                tooltip: _showMap ? s.t('List view') : s.t('Map view'),
                onPressed: () => setState(() => _showMap = !_showMap),
                icon: _showMap
                    ? Icons.view_list_outlined
                    : Icons.map_outlined,
                onTeal: true,
                visualSize: 38,
                iconSize: 18,
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: EdgeInsets.fromLTRB(edge, Space.s20, edge, Space.s32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (nextAppt != null) ...[
                      StitchCard(
                        onTap: widget.onOpenBookings,
                        padding: const EdgeInsets.all(Space.s16),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: c.primaryContainer,
                                borderRadius: Radii.md,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.calendar_today_outlined,
                                size: 20,
                                color: c.brand,
                              ),
                            ),
                            const SizedBox(width: Space.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAm ? 'ቀጣይ ቀጠሮ' : 'Next appointment',
                                    style: t.bodySmall?.copyWith(color: c.text2),
                                  ),
                                  const SizedBox(height: Space.s2),
                                  Text(
                                    '${nextAppt.appointmentDate} · ${formatEthiopianTime(nextAppt.startTime, languageCode: s.lang.name)}',
                                    style: t.titleSmall?.copyWith(
                                      fontFeatures: AppType.tabular,
                                    ),
                                  ),
                                  const SizedBox(height: Space.s2),
                                  Text(
                                    nextAppt.referenceCode,
                                    style: t.labelSmall?.copyWith(
                                      color: c.brand,
                                      fontFeatures: AppType.tabular,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: Space.s8),
                            StitchStatusBadge.forStatus(nextAppt.status),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _triggerSearch(),
                            decoration: InputDecoration(
                              hintText: isAm
                                  ? 'ተቋም፣ አገልግሎት ወይም አካባቢ ይፈልጉ'
                                  : 'Search facilities, specialties',
                              prefixIcon: const Icon(Icons.search_outlined),
                              suffixIcon:
                                  (settings.voiceAssistance &&
                                          settings.voiceSearch &&
                                          _voiceInput != null)
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: _listeningVoiceSearch
                                                  ? (isAm
                                                        ? 'ማዳመጥ አቁም'
                                                        : 'Stop listening')
                                                  : (isAm
                                                        ? 'በድምፅ ፈልግ'
                                                        : 'Voice search'),
                                              onPressed: () =>
                                                  _toggleVoiceSearch(settings),
                                              icon: Icon(
                                                _listeningVoiceSearch
                                                    ? Icons.mic
                                                    : Icons.mic_none_outlined,
                                                color: _listeningVoiceSearch
                                                    ? c.brand
                                                    : c.text2,
                                              ),
                                            ),
                                            if (_searchController.text.isNotEmpty)
                                              IconButton(
                                                tooltip:
                                                    isAm ? 'ፈልግ' : 'Search',
                                                onPressed: _triggerSearch,
                                                icon: const Icon(
                                                  Icons.arrow_forward_outlined,
                                                ),
                                              ),
                                          ],
                                        )
                                      : _searchController.text.isNotEmpty
                                      ? IconButton(
                                          tooltip: isAm ? 'ፈልግ' : 'Search',
                                          onPressed: _triggerSearch,
                                          icon: const Icon(
                                            Icons.arrow_forward_outlined,
                                          ),
                                        )
                                      : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.s8),
                        Tooltip(
                          message: isAm ? 'ትርፉ' : 'Filters',
                          child: Material(
                            color: c.brand,
                            borderRadius: Radii.md,
                            child: InkWell(
                              onTap: _openFilters,
                              borderRadius: Radii.md,
                              child: SizedBox(
                                width: 48,
                                height: 48,
                                child: Icon(
                                  Icons.tune_outlined,
                                  color: c.onBrand,
                                  size: 20,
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
                          for (final filter in const [
                            'All',
                            'Hospital',
                            'Clinic',
                            'Top rated',
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: Space.s8),
                              child: ChoiceChip(
                                avatar: filter == 'Top rated'
                                    ? Icon(
                                        Icons.star_rounded,
                                        size: 16,
                                        color: _typeFilter == filter
                                            ? c.onBrand
                                            : c.warning,
                                      )
                                    : null,
                                label: Text(s.t(filter)),
                                selected: _typeFilter == filter,
                                onSelected: (_) =>
                                    setState(() => _typeFilter = filter),
                                selectedColor: c.brand,
                                backgroundColor: c.surface1,
                                labelStyle: t.labelMedium?.copyWith(
                                  color: _typeFilter == filter
                                      ? c.onBrand
                                      : c.text1,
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
                        onDismiss: () =>
                            setState(() => _locationPanelVisible = false),
                      ),
                      const SizedBox(height: Space.s16),
                    ] else if (_locationEnabled) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 18,
                            color: c.success,
                          ),
                          const SizedBox(width: Space.s8),
                          Expanded(
                            child: Text(
                              isAm
                                  ? 'የአካባቢ መዳረሻ በርቷል። ርቀቶች ከሆስፒታል መዝገቦች ይመጣሉ፣ ከቀጥታ GPS አይደለም።'
                                  : 'Location access on. Distances come from hospital records, not a live GPS fix.',
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s12),
                    ],
                    AnimatedSwitcher(
                      duration: AppMotion.medium,
                      switchInCurve: AppMotion.ease,
                      switchOutCurve: AppMotion.ease,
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
                ),
              ),
            ),
          ),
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
    final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
    if (state is DiscoveryLoading) {
      return const ExploreScreenSkeleton(key: ValueKey('loading'));
    }
    if (state is DiscoveryFailure) {
      return StitchErrorState(
        key: const ValueKey('failure'),
        title: s.t('Unable to load facilities'),
        message: state.message,
        retryLabel: s.t('Retry'),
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
      if (_typeFilter == 'Hospital') {
        return f.facilityType.toUpperCase().contains('HOSPITAL');
      }
      if (_typeFilter == 'Clinic') {
        return f.facilityType.toUpperCase().contains('CLINIC');
      }
      if (_typeFilter == 'Top rated') {
        return f.averageRating >= 4.0;
      }
      if (_specialtyFilter != null &&
          (f.services == null ||
              !f.services!.toUpperCase().contains(
                _specialtyFilter!.toUpperCase(),
              ))) {
        return false;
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
      return Column(
        key: const ValueKey('map'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  s.t('Nearby facilities'),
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
            SizedBox(
              height: 220,
              child: ClipRRect(
                borderRadius: Radii.md,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (widget.enableMapTiles) const MapTilesFallback(),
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
                              width: 40,
                              height: 40,
                              child: Semantics(
                                label: f.name,
                                button: true,
                                selected: active,
                                child: IconButton(
                                  tooltip: f.name,
                                  onPressed: () {
                                    setState(() => _mapSelectedFacility = f);
                                    _showMapFacilityBottomSheet(f);
                                  },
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
          if (mapped.isNotEmpty) ...[
            const SizedBox(height: Space.s8),
            Text(
              isAm
                  ? 'ምሳሌያዊ የካርታ ቅድመ-እይታ። ሆስፒታልን ለማየት ምልክቱን ይንኩ።'
                  : 'Illustrative map preview. Tap a marker to preview a hospital.',
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s12),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(selectedMapFac.name, style: t.titleSmall),
                  const SizedBox(height: Space.s4),
                  Text(
                    selectedMapFac.city,
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => context.read<DiscoveryBloc>().add(
                            DiscoveryDoctorsRequested(facility: selectedMapFac),
                          ),
                          child: Text(isAm ? 'ቀጠሮ ይያዙ' : 'Book appointment'),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      OutlinedButton.icon(
                        onPressed: () => _openDirections(selectedMapFac),
                        icon: const Icon(Icons.directions_outlined, size: 18),
                        label: Text(isAm ? 'አቅጣጫዎች' : 'Directions'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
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
                  s.t('Nearby facilities'),
                  style: t.titleMedium,
                ),
              ),
              Icon(Icons.check_circle, size: 16, color: c.brand),
              const SizedBox(width: Space.s4),
              Text(
                isAm
                    ? '${visibleFacilities.length} የተረጋገጡ'
                    : '${visibleFacilities.length} verified',
                style: t.labelMedium?.copyWith(
                  color: c.brand,
                  fontFeatures: AppType.tabular,
                ),
              ),
            ],
          ),
        ),
        for (var i = 0; i < visibleFacilities.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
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
      ],
    );
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({
    required this.title,
    required this.chips,
    required this.selected,
    required this.onSelected,
    required this.isAm,
  });

  final String title;
  final List<String> chips;
  final String? selected;
  final ValueChanged<String> onSelected;
  final bool isAm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: t.labelMedium?.copyWith(color: c.text3),
        ),
        const SizedBox(height: Space.s8),
        Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            for (final chip in chips)
              FilterChip(
                label: Text(chip),
                selected: selected == chip,
                onSelected: (_) => onSelected(chip),
                selectedColor: c.brand,
                backgroundColor: c.surface1,
                labelStyle: t.labelMedium?.copyWith(
                  color: selected == chip ? c.onBrand : c.text1,
                ),
                shape: const StadiumBorder(),
                side: BorderSide(
                  color: selected == chip ? c.brand : c.borderSubtle,
                ),
                showCheckmark: false,
              ),
          ],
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
  const _FacilityCoverImage({
    required this.url,
    this.fallbackKey = '',
    this.height = 156,
  });

  final String? url;
  final String fallbackKey;
  final double height;

  static const _fallbackAssets = [
    'assets/images/facilities/hospital_1.jpg',
    'assets/images/facilities/hospital_2.jpg',
    'assets/images/facilities/hospital_3.jpg',
    'assets/images/facilities/hospital_4.jpg',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final placeholderBg = isDark ? c.brandNavy : c.brand;
    final placeholderFg = (isDark ? c.text1 : c.onBrand).withValues(
      alpha: 0.35,
    );
    final resolved = url == null ? '' : ApiConfig.resolveAssetUrl(url!);
    final assetIndex = fallbackKey.isEmpty
        ? 0
        : fallbackKey.codeUnits.fold<int>(0, (a, b) => a + b) %
              _fallbackAssets.length;
    final fallbackAsset = _fallbackAssets[assetIndex];

    Widget placeholder() => ColoredBox(
      color: placeholderBg,
      child: Center(
        child: Icon(
          Icons.local_hospital_rounded,
          size: 56,
          color: placeholderFg,
        ),
      ),
    );

    Widget assetFallback() => Image.asset(
      fallbackAsset,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => placeholder(),
    );

    return SizedBox(
      height: height,
      width: double.infinity,
      child: resolved.isEmpty
          ? assetFallback()
          : Image.network(
              resolved,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => assetFallback(),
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

    final cityLine = facility.subCity != null
        ? '${facility.city}, ${facility.subCity}'
        : facility.city;
    final areaLine = facility.distanceKm != null
        ? (isAm
              ? '$cityLine · ${facility.distanceKm!.toStringAsFixed(1)} ኪሜ ርቀት'
              : '$cityLine · ${facility.distanceKm!.toStringAsFixed(1)} km away')
        : cityLine;
    final specialties = (facility.services ?? '')
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .take(4)
        .toList();
    final isInstantConfirm = facility.approvalPolicy == 'AUTO_CONFIRM';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: Radii.lg,
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                _FacilityCoverImage(
                  url: facility.coverImageUrl,
                  fallbackKey: facility.facilityId,
                  height: 156,
                ),
                Positioned(
                  top: Space.s12,
                  left: Space.s12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s12,
                      vertical: Space.s4,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface1,
                      borderRadius: Radii.full,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isInstantConfirm
                              ? Icons.bolt_rounded
                              : Icons.verified_user_outlined,
                          size: 14,
                          color: c.brand,
                        ),
                        const SizedBox(width: Space.s4),
                        Text(
                          isAm
                              ? (isInstantConfirm ? 'ወዲያውኑ ማረጋገጫ' : 'የመቀበያ ክፍል ግምገማ')
                              : (isInstantConfirm
                                    ? 'Instant confirm'
                                    : 'Reception review'),
                          style: t.labelSmall?.copyWith(color: c.brand),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: Space.s8,
                  right: Space.s8,
                  child: StitchIconButton(
                    icon: isBookmarked
                        ? Icons.bookmark
                        : Icons.bookmark_outline,
                    tooltip: isBookmarked
                        ? (isAm ? 'ምልክት አስወግድ' : 'Remove bookmark')
                        : (isAm ? 'ምልክት አስቀምጥ' : 'Save bookmark'),
                    onPressed: onToggleBookmark,
                    filledWhite: true,
                    visualSize: 38,
                    iconSize: 18,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(facility.name, style: t.titleMedium),
                      ),
                      if (!isInstantConfirm) ...[
                        const SizedBox(width: Space.s8),
                        Icon(Icons.star_outline, size: 16, color: c.text2),
                        const SizedBox(width: Space.s4),
                        Text(
                          facility.averageRating.toStringAsFixed(1),
                          style: t.labelMedium?.copyWith(
                            color: c.text2,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: Space.s2),
                  Text(
                    facility.facilityType,
                    style: t.labelMedium?.copyWith(color: c.brand),
                  ),
                  const SizedBox(height: Space.s8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: c.brand,
                      ),
                      const SizedBox(width: Space.s4),
                      Expanded(
                        child: Text(
                          areaLine,
                          style: t.bodySmall?.copyWith(
                            color: c.text2,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (facility.operatingHours != null &&
                      facility.operatingHours!.isNotEmpty) ...[
                    const SizedBox(height: Space.s4),
                    Row(
                      children: [
                        Icon(Icons.schedule_outlined, size: 16, color: c.brand),
                        const SizedBox(width: Space.s4),
                        Expanded(
                          child: Text(
                            facility.operatingHours!,
                            style: t.bodySmall?.copyWith(
                              color: c.text2,
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (specialties.isNotEmpty) ...[
                    const SizedBox(height: Space.s12),
                    Wrap(
                      spacing: Space.s8,
                      runSpacing: Space.s4,
                      children: [
                        for (final spec in specialties)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s8,
                              vertical: Space.s4,
                            ),
                            decoration: BoxDecoration(
                              color: c.primaryContainer,
                              borderRadius: Radii.sm,
                            ),
                            child: Text(
                              spec,
                              style: t.labelSmall?.copyWith(
                                color: c.onPrimaryContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: onTap,
                          child: Text(
                            AppStrings(
                              context.watch<AppSettingsCubit>().state.language,
                            ).t('View Details'),
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      OutlinedButton.icon(
                        onPressed: onDirections,
                        icon: const Icon(Icons.directions_outlined, size: 18),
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
                  StitchStatusBadge(
                    label: appStringsOf(context).t('Verified'),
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
                  if (facility.approvalPolicy != 'AUTO_CONFIRM')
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
                        : (isAm ? 'የመቀበያ ክፍል ግምገማ' : 'Reception review'),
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
                      if (enableMapTiles) const MapTilesFallback(),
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

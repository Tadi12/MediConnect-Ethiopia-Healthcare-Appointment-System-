import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../core/services/location_service.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../domain/discovery_models.dart';
import 'location_permission_screen.dart';
import 'safe_tile_layer.dart';

enum _RouteStatus { loading, ready, unavailable }

class _LiveRouteData {
  const _LiveRouteData({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
}

AppStrings _strings(BuildContext context, {bool listen = true}) {
  try {
    final settings = listen
        ? context.watch<AppSettingsCubit>()
        : context.read<AppSettingsCubit>();
    return AppStrings(settings.state.language);
  } catch (_) {
    return AppStrings(AppLanguage.en);
  }
}

/// Screen I — hospital directions preview.
///
/// MediConnect does not invent routes or travel times. The screen shows the
/// destination, the distance recorded for the facility, and an honest
/// "route unavailable" state with a Google Maps hand-off. Live routing, once
/// connected, can drive the same loading/unavailable states.
class DirectionsScreen extends StatefulWidget {
  const DirectionsScreen({
    super.key,
    required this.facility,
    this.enableMapTiles = true,
  });

  final FacilitySummary facility;
  final bool enableMapTiles;

  @override
  State<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends State<DirectionsScreen> {
  _RouteStatus _status = _RouteStatus.unavailable;
  bool _locationShared = false;
  DeviceLocation? _origin;
  _LiveRouteData? _route;
  Timer? _timer;
  LocationService? _locationService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _locationService = AppServices.maybeOf(context)?.location;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchLiveRoute() async {
    final origin = _origin;
    final f = widget.facility;
    if (origin == null || f.latitude == null || f.longitude == null) {
      if (!mounted) return;
      setState(() {
        _route = null;
        _status = _RouteStatus.unavailable;
      });
      return;
    }

    setState(() => _status = _RouteStatus.loading);
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${origin.longitude},${origin.latitude};'
        '${f.longitude},${f.latitude}'
        '?overview=full&geometries=geojson',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        setState(() {
          _route = null;
          _status = _RouteStatus.unavailable;
        });
        return;
      }
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final routes = body['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) {
        setState(() {
          _route = null;
          _status = _RouteStatus.unavailable;
        });
        return;
      }
      final first = routes.first as Map<String, dynamic>;
      final geometry = first['geometry'] as Map<String, dynamic>?;
      final coords = geometry?['coordinates'] as List<dynamic>? ?? const [];
      final points = <LatLng>[
        for (final raw in coords)
          if (raw is List && raw.length >= 2)
            LatLng((raw[1] as num).toDouble(), (raw[0] as num).toDouble()),
      ];
      if (points.isEmpty) {
        setState(() {
          _route = null;
          _status = _RouteStatus.unavailable;
        });
        return;
      }
      final distanceKm = ((first['distance'] as num?) ?? 0).toDouble() / 1000.0;
      final durationMinutes =
          (((first['duration'] as num?) ?? 0).toDouble() / 60.0).round().clamp(
            1,
            9999,
          );
      setState(() {
        _route = _LiveRouteData(
          points: points,
          distanceKm: distanceKm,
          durationMinutes: durationMinutes,
        );
        _status = _RouteStatus.ready;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _route = null;
        _status = _RouteStatus.unavailable;
      });
    }
  }

  void _retry() {
    _timer?.cancel();
    if (_origin != null) {
      unawaited(_fetchLiveRoute());
      return;
    }
    setState(() => _status = _RouteStatus.loading);
    _timer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _status = _RouteStatus.unavailable);
    });
  }

  String get _mapsQuery {
    final f = widget.facility;
    if (f.latitude != null && f.longitude != null) {
      return '${f.latitude},${f.longitude}';
    }
    return '${f.name}, ${f.address}, ${f.city}';
  }

  String get _mapsUrl =>
      'https://www.google.com/maps/search/?api=1&query='
      '${Uri.encodeComponent(_mapsQuery)}';

  Future<void> _copyMapsLink() async {
    await Clipboard.setData(ClipboardData(text: _mapsUrl));
    if (!mounted) return;
    final s = _strings(context, listen: false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.pick(
            en: 'Google Maps link copied. Paste it into a browser or the Maps app.',
            am: 'የGoogle Maps አገናኝ ተቀድቷል። ወደ አሳሽ ወይም የMaps መተግበሪያ ይለጥፉት።',
            om: 'Geessituun Google Maps waraabameera. Biraawuzarii ykn appii Maps keessatti maxxansaa.',
            ti: 'ሊንክ Google Maps ተቐዲሑ ኣሎ። ናብ መርበብ ወይ መተግበሪ Maps ለጥፍዎ።',
          ),
        ),
      ),
    );
  }

  Future<void> _requestLocation() async {
    final granted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const LocationPermissionScreen()),
    );
    if (!mounted || granted == null) return;
    DeviceLocation? origin;
    if (granted) {
      // Cached in didChangeDependencies: maybeOf() registers an inherited
      // dependency and must not be called from async callbacks like this.
      final service = _locationService;
      if (service != null) {
        origin = await service.currentLocation();
        if (!mounted) return;
      }
    }
    setState(() {
      _locationShared = granted;
      _origin = origin;
    });
    if (granted && origin != null) {
      unawaited(_fetchLiveRoute());
    }
    if (!granted) {
      final s = _strings(context, listen: false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            s.pick(
              en: 'Continuing without a starting location.',
              am: 'ያለ የመነሻ አካባቢ በመቀጠል ላይ።',
              om: 'Bakka ka\'umsaa malee itti fufaa jira.',
              ti: 'ብዘይ መበገሲ ቦታ ይቕጽል ኣሎ።',
            ),
          ),
        ),
      );
    }
  }

  double? get _straightLineKm {
    final origin = _origin;
    final f = widget.facility;
    if (origin == null || f.latitude == null || f.longitude == null) {
      return null;
    }
    final meters = const Distance().as(
      LengthUnit.Meter,
      LatLng(origin.latitude, origin.longitude),
      LatLng(f.latitude!, f.longitude!),
    );
    return meters / 1000;
  }

  String _startingStatus(AppStrings s) {
    if (!_locationShared) {
      return s.pick(
        en: 'Not shared · directions use the hospital record only',
        am: 'አልተጋራም · አቅጣጫዎች የሆስፒታሉን መዝገብ ብቻ ይጠቀማሉ',
        om: 'Hin qoodamne · kallattiin galmee hospitaalaa qofa fayyadama',
        ti: 'ኣይተኻፈለን · ኣንፈት መዝገብ ሆስፒታል ጥራይ ይጥቀም',
      );
    }
    final km = _straightLineKm;
    if (km == null) {
      return s.pick(
        en: 'Location permission on · current position unavailable',
        am: 'የአካባቢ ፈቃድ በርቷል · የአሁኑ ቦታ አልተገኘም',
        om: 'Hayyamni bakkaa banaadha · bakki ammaa hin argamne',
        ti: 'ፍቓድ ቦታ ክፉት እዩ · ሕዚ ዘሎ ቦታ ኣይተረኽበን',
      );
    }
    return s.pick(
      en: 'Current location · ${km.toStringAsFixed(1)} km straight line',
      am: 'የአሁኑ አካባቢ · ${km.toStringAsFixed(1)} ኪሜ ቀጥታ መስመር',
      om: 'Bakka ammaa · ${km.toStringAsFixed(1)} km sarara qajeelaa',
      ti: 'ሕዚ ዘሎ ቦታ · ${km.toStringAsFixed(1)} ኪሜ ቀጥታ መስመር',
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.facility;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final s = _strings(context);

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.t('Hospital Directions'),
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: s.t('Back'),
          ),
          onRefresh: () async {
            _retry();
          },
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StitchCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: c.primaryContainer,
                                borderRadius: Radii.md,
                              ),
                              child: Icon(
                                Icons.local_hospital,
                                color: c.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: Space.s12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Destination'),
                                  style: t.labelMedium?.copyWith(
                                    color: c.text2,
                                  ),
                                ),
                                const SizedBox(height: Space.s4),
                                Text(f.name, style: t.titleMedium),
                                const SizedBox(height: Space.s4),
                                Text(
                                  '${f.address}, ${f.city}',
                                  style: t.bodyMedium?.copyWith(color: c.text2),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    _LocationPreview(
                      facility: f,
                      origin: _origin,
                      route: _route,
                      enableTiles: widget.enableMapTiles,
                      s: s,
                    ),
                    const SizedBox(height: Space.s8),
                    Text(
                      _route != null
                          ? s.pick(
                              en: 'Live driving route preview · ${_route!.distanceKm.toStringAsFixed(1)} km · ~${_route!.durationMinutes} min',
                              am: 'የቀጥታ መንገድ ቅድመ እይታ · ${_route!.distanceKm.toStringAsFixed(1)} ኪሜ · ~${_route!.durationMinutes} ደቂቃ',
                              om: 'Ilaalcha duraa daandii kallattii · ${_route!.distanceKm.toStringAsFixed(1)} km · ~daqiiqaa ${_route!.durationMinutes}',
                              ti: 'ቅድመ-ትርኢት ቀጥታ መንገዲ · ${_route!.distanceKm.toStringAsFixed(1)} ኪሜ · ~${_route!.durationMinutes} ደቒቕ',
                            )
                          : s.pick(
                              en: 'Tap "Use location" below to preview the live route.',
                              am: 'የቀጥታ መንገዱን ለማየት ከታች "አካባቢ ተጠቀም" የሚለውን ይንኩ።',
                              om: 'Daandii kallattii ilaaluuf gadi "Bakka fayyadami" tuqaa.',
                              ti: 'ቀጥታ መንገዲ ንምርኣይ ኣብ ታሕቲ "ቦታ ተጠቐም" ጠውቑ።',
                            ),
                      textAlign: TextAlign.center,
                      style: t.bodySmall?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s16),
                    _RouteStatusCard(
                      status: _status,
                      facility: f,
                      route: _route,
                      s: s,
                      onRetry: _retry,
                      onCopyMapsLink: _copyMapsLink,
                    ),
                    const SizedBox(height: Space.s16),
                    StitchCard(
                      padding: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s16,
                          vertical: Space.s8,
                        ),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final details = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Starting location'),
                                  style: t.titleSmall,
                                ),
                                const SizedBox(height: Space.s2),
                                Text(
                                  _startingStatus(s),
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                              ],
                            );
                            final action = TextButton(
                              onPressed: _requestLocation,
                              child: Text(
                                _locationShared
                                    ? s.t('Change')
                                    : s.t('Use location'),
                              ),
                            );
                            if (constraints.maxWidth < 400) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.my_location,
                                        size: 20,
                                        color: c.text2,
                                      ),
                                      const SizedBox(width: Space.s12),
                                      Expanded(child: details),
                                    ],
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: action,
                                  ),
                                ],
                              );
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.my_location,
                                  size: 20,
                                  color: c.text2,
                                ),
                                const SizedBox(width: Space.s12),
                                Expanded(child: details),
                                const SizedBox(width: Space.s8),
                                action,
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, size: 20, color: c.text2),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: Text(
                            s.pick(
                              en: 'MediConnect shows the distance saved in the facility record. Travel time and turn-by-turn routes are not estimated when live routing is unavailable.',
                              am: 'MediConnect በተቋሙ መዝገብ የተቀመጠውን ርቀት ያሳያል። ቀጥታ መንገድ ሲገኝ የጉዞ ጊዜ እና ደረጃ በደረጃ መንገዶች አይገመቱም።',
                              om: 'MediConnect fageenya galmee dhaabbataa keessatti kuufame agarsiisa. Yeroon imalaa fi qajeelfamni daandii kallattii yoo hin argamne hin tilmaamamu.',
                              ti: 'MediConnect ኣብ መዝገብ ትካል ዝተዓቀበ ርሕቀት የርኢ። ቀጥታ መስመር እንተዘይተረኺቡ ግዜ ጉዕዞ ኣይግመትን።',
                            ),
                            style: t.bodySmall?.copyWith(color: c.text2),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationPreview extends StatelessWidget {
  const _LocationPreview({
    required this.facility,
    this.origin,
    this.route,
    required this.enableTiles,
    required this.s,
  });

  final FacilitySummary facility;
  final DeviceLocation? origin;
  final _LiveRouteData? route;
  final bool enableTiles;
  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasPoint = facility.latitude != null && facility.longitude != null;

    if (!hasPoint) {
      return StitchCard(
        child: SizedBox(
          height: 160,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.map_outlined, size: 32, color: c.text3),
                const SizedBox(height: Space.s8),
                Text(
                  s.t('Map location unavailable'),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: c.text2),
                ),
                const SizedBox(height: Space.s2),
                Text(
                  s.pick(
                    en: 'Use the address above to find this hospital.',
                    am: 'ይህን ሆስፒታል ለማግኘት ከላይ ያለውን አድራሻ ይጠቀሙ።',
                    om: 'Hospitaala kana argachuuf teessoo olitti jiru fayyadamaa.',
                    ti: 'ነዚ ሆስፒታል ንምርካብ ኣብ ላዕሊ ዘሎ ኣድራሻ ተጠቐሙ።',
                  ),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: c.text3),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final destPoint = LatLng(facility.latitude!, facility.longitude!);
    final originPoint = origin != null
        ? LatLng(origin!.latitude, origin!.longitude)
        : null;
    final routePoints = route?.points ?? const <LatLng>[];
    final boundsPoints = routePoints.isNotEmpty
        ? routePoints
        : (originPoint != null ? [originPoint, destPoint] : const <LatLng>[]);

    return StitchCard(
      padding: const EdgeInsets.all(Space.s8),
      child: ClipRRect(
        borderRadius: Radii.md,
        child: SizedBox(
          height: 220,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (enableTiles) MapTilesFallback(s: s),
              FlutterMap(
                key: ValueKey(
                  'route-map-${originPoint?.latitude}-${originPoint?.longitude}-${routePoints.length}',
                ),
                options: MapOptions(
                  initialCenter: destPoint,
                  initialZoom: 14,
                  initialCameraFit: boundsPoints.length >= 2
                      ? CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(boundsPoints),
                          padding: const EdgeInsets.all(36),
                        )
                      : null,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom,
                  ),
                ),
                children: [
                  if (enableTiles) const SafeMapTiles(),
                  if (routePoints.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: routePoints,
                          color: c.brand,
                          strokeWidth: 4.5,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (originPoint != null)
                        Marker(
                          point: originPoint,
                          width: 36,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.onBrand,
                              shape: BoxShape.circle,
                              border: Border.all(color: c.brand, width: 3),
                              boxShadow: AppShadow.s1,
                            ),
                            child: Icon(
                              Icons.my_location,
                              size: 16,
                              color: c.brand,
                            ),
                          ),
                        ),
                      Marker(
                        point: destPoint,
                        width: 48,
                        height: 48,
                        child: Semantics(
                          label: s.pick(
                            en: '${facility.name} location',
                            am: '${facility.name} የሚያሳይ ካርታ',
                            om: 'Bakka ${facility.name}',
                            ti: 'ቦታ ${facility.name}',
                          ),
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
    );
  }
}

class _RouteStatusCard extends StatelessWidget {
  const _RouteStatusCard({
    required this.status,
    required this.facility,
    this.route,
    required this.s,
    required this.onRetry,
    required this.onCopyMapsLink,
  });

  final _RouteStatus status;
  final FacilitySummary facility;
  final _LiveRouteData? route;
  final AppStrings s;
  final VoidCallback onRetry;
  final VoidCallback onCopyMapsLink;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final loading = status == _RouteStatus.loading;
    final ready = status == _RouteStatus.ready && route != null;

    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            liveRegion: true,
            label: loading
                ? s.pick(
                    en: 'Calculating route. Fetching distance and travel time.',
                    am: 'መንገድ በመስላት ላይ። ርቀት እና የጉዞ ጊዜ በመጠየቅ ላይ።',
                    om: 'Daandii shallagamaa jira. Fageenyaa fi yeroo imalaa fidaa jira.',
                    ti: 'መንገዲ ይጽብጸብ ኣሎ። ርሕቀትን ግዜ ጉዕዞን ይድለ ኣሎ።',
                  )
                : ready
                ? s.pick(
                    en: 'Live route ready. ${route!.distanceKm.toStringAsFixed(1)} km, ${route!.durationMinutes} minutes.',
                    am: 'የቀጥታ መንገድ ዝግጁ ነው። ${route!.distanceKm.toStringAsFixed(1)} ኪሜ፣ ${route!.durationMinutes} ደቂቃ።',
                    om: 'Daandiin kallattii qophaa\'eera. ${route!.distanceKm.toStringAsFixed(1)} km, daqiiqaa ${route!.durationMinutes}.',
                    ti: 'ቀጥታ መንገዲ ተዳልዩ ኣሎ። ${route!.distanceKm.toStringAsFixed(1)} ኪሜ፣ ${route!.durationMinutes} ደቒቕ።',
                  )
                : s.pick(
                    en: 'Route data unavailable. You can copy the hospital location to Google Maps.',
                    am: 'የመንገድ መረጃ አይገኝም። የሆስፒታሉን አካባቢ ወደ Google Maps መቅዳት ይችላሉ።',
                    om: 'Odeeffannoon daandii hin argamne. Bakka hospitaalaa gara Google Maps waraabuu dandeessu.',
                    ti: 'ሓበሬታ መንገዲ ኣይርከብን። ቦታ ሆስፒታል ናብ Google Maps ክትቀድሑ ትኽእሉ።',
                  ),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (loading)
                        const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      else if (ready)
                        Icon(Icons.directions_car, size: 20, color: c.brand)
                      else
                        Icon(Icons.directions_off, size: 20, color: c.text2),
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: Text(
                          loading
                              ? s.t('Calculating route')
                              : ready
                              ? s.t('Live route ready')
                              : s.t('Route data unavailable'),
                          style: t.titleSmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    loading
                        ? s.pick(
                            en: 'Fetching distance and travel time to ${facility.name}.',
                            am: 'ወደ ${facility.name} ያለው ርቀት እና የጉዞ ጊዜ በመጠየቅ ላይ።',
                            om: 'Fageenyaa fi yeroo imalaa gara ${facility.name} fidaa jira.',
                            ti: 'ናብ ${facility.name} ዘሎ ርሕቀትን ግዜ ጉዕዞን ይድለ ኣሎ።',
                          )
                        : ready
                        ? s.pick(
                            en: 'Driving route to ${facility.name} is shown on the map above.',
                            am: 'ወደ ${facility.name} የሚወስደው የመኪና መንገድ ከላይ በካርታው ላይ ተስሏል።',
                            om: 'Daandiin konkolaataa gara ${facility.name} kaartaa olitti agarsiifameera.',
                            ti: 'መንገዲ መኪና ናብ ${facility.name} ኣብ ላዕሊ ኣብ ካርታ ተራእዩ ኣሎ።',
                          )
                        : s.pick(
                            en: 'Live route preview could not be retrieved. You can still copy the hospital location to Google Maps.',
                            am: 'የቀጥታ የመንገድ ቅድመ እይታ ሊመጣ አልቻለም። የሆስፒታሉን አካባቢ ወደ Google Maps መቅዳት ይችላሉ።',
                            om: 'Ilaalchi duraa daandii kallattii argamuu hin dandeenye. Bakka hospitaalaa gara Google Maps waraabuu dandeessu.',
                            ti: 'ቅድመ-ትርኢት ቀጥታ መንገዲ ምርካብ ኣይተኻእለን። ቦታ ሆስፒታል ናብ Google Maps ክትቀድሑ ትኽእሉ።',
                          ),
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ],
              ),
            ),
          ),
          if (!loading) ...[
            const SizedBox(height: Space.s16),
            _FactRow(
              label: ready
                  ? s.t('Driving distance')
                  : s.t('Distance from record'),
              value: ready
                  ? '${route!.distanceKm.toStringAsFixed(1)} km'
                  : facility.distanceKm == null
                  ? s.t('Not recorded')
                  : '${facility.distanceKm!.toStringAsFixed(1)} km '
                        '${s.t('(straight line)')}',
            ),
            const SizedBox(height: Space.s8),
            _FactRow(
              label: s.t('Travel time'),
              value: ready
                  ? s.pick(
                      en: '~${route!.durationMinutes} min',
                      am: '~${route!.durationMinutes} ደቂቃ',
                      om: '~daqiiqaa ${route!.durationMinutes}',
                      ti: '~${route!.durationMinutes} ደቒቕ',
                    )
                  : s.t('Unavailable without live routing'),
            ),
            const SizedBox(height: Space.s16),
            FilledButton.icon(
              onPressed: onCopyMapsLink,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: const Icon(Icons.open_in_new),
              label: Text(s.t('Copy Google Maps link')),
            ),
            const SizedBox(height: Space.s8),
          ],
          OutlinedButton.icon(
            onPressed: loading ? null : onRetry,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: const Icon(Icons.refresh),
            label: Text(loading ? s.t('Calculating…') : s.t('Refresh route')),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
        ),
        const SizedBox(width: Space.s12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: t.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: AppType.tabular,
            ),
          ),
        ),
      ],
    );
  }
}

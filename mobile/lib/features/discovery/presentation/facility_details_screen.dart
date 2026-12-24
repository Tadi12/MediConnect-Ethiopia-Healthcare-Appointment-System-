import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../domain/discovery_models.dart';
import '../data/discovery_api_client.dart';
import 'directions_screen.dart';
import 'doctor_profile_screen.dart';
import 'safe_tile_layer.dart';

/// Shared hospital/facility details screen.
///
/// Every facility card opens this screen with its own [FacilitySummary].
/// The screen loads the doctors for that facility and lets the patient pick
/// one to book an appointment.
class FacilityDetailsScreen extends StatefulWidget {
  const FacilityDetailsScreen({
    super.key,
    required this.facility,
    required this.api,
    required this.onSelectDoctor,
    this.enableMapTiles = true,
  });

  final FacilitySummary facility;
  final DiscoveryGateway api;
  final void Function(DoctorSummary doctor) onSelectDoctor;
  final bool enableMapTiles;

  @override
  State<FacilityDetailsScreen> createState() => _FacilityDetailsScreenState();
}

class _FacilityDetailsScreenState extends State<FacilityDetailsScreen> {
  List<DoctorSummary>? _doctors;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDoctors();
  }

  Future<void> _loadDoctors() async {
    try {
      final doctors = await widget.api.listDoctors(
        facilityId: widget.facility.facilityId,
      );
      if (!mounted) return;
      setState(() {
        _doctors = doctors;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load doctors for this facility. Try again.';
        _loading = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _loadDoctors();
  }

  @override
  Widget build(BuildContext context) {
    final s = appStringsOf(context);
    final isAm = s.isAm;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final facility = widget.facility;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return Material(
          color: c.bg,
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: facility.name,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            onRefresh: _loadDoctors,
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    edge,
                    Space.s20,
                    edge,
                    Space.s32,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (facility.coverImageUrl != null &&
                          facility.coverImageUrl!.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: Radii.lg,
                          child: FacilityCoverImage(
                            url: facility.coverImageUrl!,
                            fallbackKey: facility.facilityId,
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
                                Expanded(
                                  child: Text(
                                    facility.name,
                                    style: t.titleLarge,
                                  ),
                                ),
                                const SizedBox(width: Space.s8),
                                StitchStatusBadge(
                                  label: s.t('Verified'),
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
                                        facility.averageRating.toStringAsFixed(
                                          1,
                                        ),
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
                                      ? (isAm
                                            ? 'ወዲያውኑ የተረጋገጠ'
                                            : 'Instant confirm')
                                      : (isAm
                                            ? 'የመቀበያ ክፍል ግምገማ'
                                            : 'Reception review'),
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                              ],
                            ),
                            const SizedBox(height: Space.s8),
                            if (facility.operatingHours != null &&
                                facility.operatingHours!.isNotEmpty) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                '${isAm ? 'ሰዓቶች' : 'Hours'}: ${facility.operatingHours}',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                            ],
                            if (facility.phone != null &&
                                facility.phone!.isNotEmpty) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                '${isAm ? 'ስልክ' : 'Phone'}: ${facility.phone}',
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
                                '${s.t('Services')}: ${s.serviceList(facility.services)}',
                                style: t.bodySmall?.copyWith(color: c.text2),
                              ),
                            ],
                            if (facility.about != null &&
                                facility.about!.isNotEmpty) ...[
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
                        enableMapTiles: widget.enableMapTiles,
                        isAm: isAm,
                      ),
                      const SizedBox(height: Space.s16),
                      ..._buildDoctors(isAm, t, c),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _openDoctorProfile(DoctorSummary doctor) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => DoctorProfileScreen(
          doctor: doctor,
          facilityName: widget.facility.name,
          onBook: () {
            Navigator.of(routeContext).pop();
            widget.onSelectDoctor(doctor);
          },
        ),
      ),
    );
  }

  List<Widget> _buildDoctors(bool isAm, TextTheme t, AppColors c) {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: Space.s24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_error != null) {
      return [
        StitchCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_error!, style: t.bodyMedium?.copyWith(color: c.text2)),
              const SizedBox(height: Space.s12),
              OutlinedButton(
                onPressed: _retry,
                child: Text(isAm ? 'እንደገና ሞክር' : 'Retry'),
              ),
            ],
          ),
        ),
      ];
    }
    final doctors = _doctors ?? const <DoctorSummary>[];
    if (doctors.isEmpty) {
      return [
        StitchEmptyState(
          icon: Icons.medical_services_outlined,
          title: isAm ? 'ምንም ዶክተር አልተገኘም' : 'No doctors available',
          subtitle: isAm
              ? 'ለዚህ ተቋም ንቁ ዶክተሮች አልተዘረዘሩም።'
              : 'No active doctors listed for this facility.',
        ),
      ];
    }
    return doctors
        .map(
          (doc) => Padding(
            padding: const EdgeInsets.only(bottom: Space.s12),
            child: StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ApiConfig.resolveAssetUrl(doc.profilePictureUrl)
                          .isNotEmpty)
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
                            ApiConfig.resolveAssetUrl(doc.profilePictureUrl),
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
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _openDoctorProfile(doc),
                          child: Text(isAm ? 'መገለጫ' : 'View Profile'),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => widget.onSelectDoctor(doc),
                          child: Text(isAm ? 'አሁን ይያዙ' : 'Book Now'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        )
        .toList();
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

/// Cover photo for a facility card or details page. Falls back to a shipped
/// hospital image, then to a plain placeholder, when the network image fails.
class FacilityCoverImage extends StatelessWidget {
  const FacilityCoverImage({
    super.key,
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

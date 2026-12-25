import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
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
    return [
      _DoctorLensSlider(
        doctors: doctors,
        isAm: isAm,
        onViewProfile: _openDoctorProfile,
        onBook: widget.onSelectDoctor,
      ),
    ];
  }
}

/// Horizontal doctor slider with a lens fixed at the middle of the frame.
///
/// Fast scrolling adds bulge. Slides passing through the lens swell toward
/// the viewer and bend, then flatten again as the scroll settles.
class _DoctorLensSlider extends StatefulWidget {
  const _DoctorLensSlider({
    required this.doctors,
    required this.isAm,
    required this.onViewProfile,
    required this.onBook,
  });

  final List<DoctorSummary> doctors;
  final bool isAm;
  final void Function(DoctorSummary doctor) onViewProfile;
  final void Function(DoctorSummary doctor) onBook;

  @override
  State<_DoctorLensSlider> createState() => _DoctorLensSliderState();
}

class _DoctorLensSliderState extends State<_DoctorLensSlider>
    with SingleTickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _offset = ValueNotifier<double>(0);
  final ValueNotifier<double> _bulge = ValueNotifier<double>(0);
  final ValueNotifier<int> _page = ValueNotifier<int>(0);
  late final AnimationController _settleController;
  Timer? _settleTimer;
  double _lastOffset = 0;
  double _extent = 1;

  @override
  void initState() {
    super.initState();
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..addListener(_onSettleTick);
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final offset = _scrollController.offset;
    final delta = (offset - _lastOffset).abs();
    _lastOffset = offset;
    _offset.value = offset;
    final count = widget.doctors.length;
    if (count > 0) {
      _page.value = (offset / _extent).round().clamp(0, count - 1);
    }
    final target = math.min(0.14, delta * 0.008);
    if (target > _bulge.value) {
      _settleController.stop();
      _bulge.value = target;
    }
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 90), _startSettle);
  }

  double _settleStart = 0;

  void _startSettle() {
    _settleStart = _bulge.value;
    _settleController.forward(from: 0);
  }

  void _onSettleTick() {
    _bulge.value = _settleStart * (1 - _settleController.value);
  }

  void _goToPage(int index) {
    if (!_scrollController.hasClients) return;
    final target = (index * _extent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    _settleController.dispose();
    _scrollController.dispose();
    _offset.dispose();
    _bulge.dispose();
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = widget.doctors.length;
        if (count == 0) return const SizedBox.shrink();
        final viewport = constraints.maxWidth;
        final cardWidth = math.min(viewport * 0.72, 300.0);
        const gap = Space.s12;
        final sidePad = math.max(0.0, (viewport - cardWidth) / 2);
        final extent = cardWidth + gap;
        _extent = extent;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 344,
              child: ListView.separated(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                padding: EdgeInsets.symmetric(horizontal: sidePad),
                itemCount: count,
                separatorBuilder: (_, _) => const SizedBox(width: gap),
                itemBuilder: (context, index) {
                  return SizedBox(
                    width: cardWidth,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_offset, _bulge]),
                      builder: (context, child) {
                        final center =
                            sidePad +
                            index * extent +
                            cardWidth / 2 -
                            _offset.value;
                        final raw = (center - viewport / 2) / (viewport / 2);
                        final d = raw.clamp(-1.0, 1.0);
                        // Lens influence is strongest at the middle of the frame.
                        final influence = math.exp(-math.pow(d * 2.6, 2));
                        final b = _bulge.value * influence;
                        final scaleX = 1 + b * 0.75;
                        final scaleY = 1 + b * 1.35;
                        final angle = -d * b * 0.55;
                        final matrix = Matrix4.identity()
                          ..setEntry(3, 2, 0.0016)
                          ..rotateY(angle)
                          ..scaleByDouble(scaleX, scaleY, 1, 1);
                        return Transform(
                          alignment: Alignment.center,
                          transform: matrix,
                          child: child,
                        );
                      },
                      child: _DoctorSlideCard(
                        doctor: widget.doctors[index],
                        isAm: widget.isAm,
                        onViewProfile: () =>
                            widget.onViewProfile(widget.doctors[index]),
                        onBook: () => widget.onBook(widget.doctors[index]),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (count > 1) ...[
              const SizedBox(height: Space.s12),
              _SliderDots(count: count, page: _page, onSelected: _goToPage),
            ],
          ],
        );
      },
    );
  }
}

class _DoctorSlideCard extends StatelessWidget {
  const _DoctorSlideCard({
    required this.doctor,
    required this.isAm,
    required this.onViewProfile,
    required this.onBook,
  });

  final DoctorSummary doctor;
  final bool isAm;
  final VoidCallback onViewProfile;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final picture = ApiConfig.resolveAssetUrl(doctor.profilePictureUrl);
    final bio = doctor.bio?.trim() ?? '';

    Widget avatar(double size) {
      final fallback = StitchAvatar(name: doctor.fullName, size: size);
      if (picture.isEmpty) return fallback;
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.surface1,
          borderRadius: Radii.full,
          border: Border.all(color: c.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.network(
          picture,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }

    return StitchCard(
      padding: const EdgeInsets.all(Space.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: Space.s12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  c.brand.withValues(alpha: 0.16),
                  c.brandCyan.withValues(alpha: 0.14),
                ],
              ),
              borderRadius: Radii.lg,
            ),
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.surface1,
                  border: Border.all(color: c.brand, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: c.brand.withValues(alpha: 0.18),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: avatar(72.0),
              ),
            ),
          ),
          const SizedBox(height: Space.s12),
          Text(
            doctor.fullName,
            style: t.titleMedium,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (doctor.qualification != null &&
              doctor.qualification!.isNotEmpty) ...[
            const SizedBox(height: Space.s2),
            Text(
              doctor.qualification!,
              style: t.bodySmall?.copyWith(color: c.text2),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: Space.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _InfoPill(
                icon: Icons.payments_outlined,
                label: '${doctor.consultationFeeEtb.toStringAsFixed(0)} ETB',
              ),
              const SizedBox(width: Space.s4),
              Flexible(
                child: _InfoPill(
                  icon: Icons.translate_rounded,
                  label: doctor.spokenLanguages,
                ),
              ),
            ],
          ),
          if (bio.isNotEmpty) ...[
            const SizedBox(height: Space.s8),
            Expanded(
              child: Text(
                bio,
                style: t.bodySmall?.copyWith(color: c.text2),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else
            const Spacer(),
          const SizedBox(height: Space.s8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onViewProfile,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                    minimumSize: const Size(0, 40),
                  ),
                  child: Text(
                    isAm ? 'መገለጫ' : 'View Profile',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: FilledButton(
                  onPressed: onBook,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                    minimumSize: const Size(0, 40),
                  ),
                  child: Text(
                    isAm ? 'አሁን ይያዙ' : 'Book Now',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.s8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: Radii.full,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: c.brand),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: t.labelSmall?.copyWith(
                color: c.text2,
                fontFeatures: AppType.tabular,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dots under the doctor slider. The active dot grows into a pill.
class _SliderDots extends StatelessWidget {
  const _SliderDots({
    required this.count,
    required this.page,
    required this.onSelected,
  });

  final int count;
  final ValueListenable<int> page;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<int>(
      valueListenable: page,
      builder: (context, active, _) {
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s8,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: c.surface1,
            borderRadius: Radii.full,
            border: Border.all(color: c.borderSubtle),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Semantics(
                  button: true,
                  selected: i == active,
                  label: '${i + 1} / $count',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 6,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        width: i == active ? 22.0 : 8.0,
                        height: 8.0,
                        decoration: BoxDecoration(
                          color: i == active ? c.brand : c.borderStrong,
                          borderRadius: Radii.full,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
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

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
            if (state is DiscoveryLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state is DiscoveryFailure)
              Column(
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
              )
            else if (state is DiscoveryLoaded) ...[
              if (state.selectedFacility != null) ...[
                _SelectedFacilityDoctors(
                  facility: state.selectedFacility!,
                  doctors: state.doctors,
                  isAm: isAm,
                  onBack: () => context
                      .read<DiscoveryBloc>()
                      .add(const DiscoveryLoadRequested()),
                  onSelectDoctor: (doc) =>
                      widget.onSelectDoctor(state.selectedFacility!, doc),
                ),
              ] else if (state.facilities.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s16),
                    child: Text(
                      isAm
                          ? 'ምንም የተረጋገጡ ተቋማት አልተገኙም።'
                          : 'No verified facilities match your search.',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ),
                )
              else if (_showMap)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s12),
                    child: AspectRatio(
                      aspectRatio: 1.2,
                      child: ClipRRect(
                        borderRadius: Radii.md,
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(
                              state.facilities.first.latitude ?? 9.0205,
                              state.facilities.first.longitude ?? 38.7495,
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
                              markers: state.facilities
                                  .where((f) =>
                                      f.latitude != null && f.longitude != null)
                                  .map(
                                    (f) => Marker(
                                      point: LatLng(f.latitude!, f.longitude!),
                                      width: 48,
                                      height: 48,
                                      child: IconButton(
                                        tooltip: f.name,
                                        onPressed: () => context
                                            .read<DiscoveryBloc>()
                                            .add(DiscoveryDoctorsRequested(
                                                facility: f)),
                                        icon: Icon(
                                          Icons.location_on_outlined,
                                          color: c.brand,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                ...(_savedOnly
                        ? state.facilities
                            .where((f) => _bookmarkedIds.contains(f.facilityId))
                        : state.facilities)
                    .map(
                  (fac) => Padding(
                    padding: const EdgeInsets.only(bottom: Space.s12),
                    child: Card(
                      child: InkWell(
                        borderRadius: Radii.lg,
                        onTap: () => context
                            .read<DiscoveryBloc>()
                            .add(DiscoveryDoctorsRequested(facility: fac)),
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
                                      fac.name,
                                      style: t.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _bookmarkedIds
                                            .contains(fac.facilityId)
                                        ? 'Remove bookmark'
                                        : 'Save bookmark',
                                    onPressed: () => setState(() {
                                      if (_bookmarkedIds
                                          .contains(fac.facilityId)) {
                                        _bookmarkedIds.remove(fac.facilityId);
                                      } else {
                                        _bookmarkedIds.add(fac.facilityId);
                                      }
                                    }),
                                    icon: Icon(
                                      _bookmarkedIds.contains(fac.facilityId)
                                          ? Icons.bookmark
                                          : Icons.bookmark_outline,
                                      size: 20,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                '${fac.facilityType} · ${fac.city}${fac.subCity != null ? ', ${fac.subCity}' : ''}',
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
                                        fac.averageRating.toStringAsFixed(1),
                                        style: t.bodySmall?.copyWith(
                                          color: c.text3,
                                          fontFeatures: AppType.tabular,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    fac.approvalPolicy == 'AUTO_CONFIRM'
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
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _SelectedFacilityDoctors extends StatelessWidget {
  const _SelectedFacilityDoctors({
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

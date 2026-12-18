import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../design/tokens.dart';

/// OpenStreetMap tile layer that degrades gracefully offline.
///
/// Tile-load failures (dead network, socket timeouts, OSM rate limits)
/// must never break the surrounding screen: after repeated failures the
/// layer removes itself, revealing [MapTilesFallback] placed behind the
/// map (markers stay visible on top). Buffer sizes are kept minimal for
/// these mostly-static preview maps so a burst of tile requests cannot
/// exhaust the platform HTTP connection pool.
class SafeMapTiles extends StatefulWidget {
  const SafeMapTiles({super.key});

  @override
  State<SafeMapTiles> createState() => _SafeMapTilesState();
}

class _SafeMapTilesState extends State<SafeMapTiles> {
  int _errorCount = 0;
  bool _failed = false;

  void _onTileError(TileImage tile, Object error, StackTrace? stackTrace) {
    if (!mounted || _failed) return;
    _errorCount++;
    if (_errorCount >= 3) {
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    return TileLayer(
      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      userAgentPackageName: 'et.mediconnect.mediconnect_mobile',
      panBuffer: 0,
      keepBuffer: 1,
      maxNativeZoom: 18,
      errorTileCallback: _onTileError,
    );
  }
}

/// Placeholder shown behind the map while tiles load, and permanently
/// when tiles cannot load (offline). Markers render above it.
class MapTilesFallback extends StatelessWidget {
  const MapTilesFallback({super.key, this.s});

  final AppStrings? s;

  AppStrings _strings(BuildContext context) {
    if (s != null) return s!;
    try {
      return AppStrings(context.watch<AppSettingsCubit>().state.language);
    } catch (_) {
      return AppStrings(AppLanguage.en);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final strings = _strings(context);
    return Container(
      color: c.surface2,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.map_outlined, size: 28, color: c.text3),
          const SizedBox(height: Space.s8),
          Text(
            strings.pick(
              en: 'Map tiles unavailable offline',
              am: 'ካርታው በመስመር ላይ በማይኖርበት ጊዜ አይገኝም',
              om: 'Kaartaawwan tooraan ala hin argaman',
              ti: 'ካርታ ብዘይ ኢንተርነት ኣይርከብን',
            ),
            style: t.bodySmall?.copyWith(color: c.text2),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

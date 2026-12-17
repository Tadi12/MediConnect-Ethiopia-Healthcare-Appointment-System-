import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../core/services/location_service.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

bool _isAmharic(BuildContext context) {
  try {
    return context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
  } catch (_) {
    return false;
  }
}

/// Screen J — optional location permission rationale.
///
/// When the app provides a [LocationService], the primary action asks the
/// device for real location access and reports denied/unavailable outcomes
/// honestly. Without a service (widget tests, previews) the screen keeps its
/// rationale-only behaviour and returns the chosen outcome.
///
/// Returns `true` when location access is granted and `false` when the person
/// chooses to continue without it. Manual search stays available either way.
class LocationPermissionScreen extends StatefulWidget {
  const LocationPermissionScreen({super.key});

  @override
  State<LocationPermissionScreen> createState() =>
      _LocationPermissionScreenState();
}

class _LocationPermissionScreenState extends State<LocationPermissionScreen> {
  LocationService? _service;
  bool _resolved = false;
  bool _requesting = false;
  LocationAccess? _failure;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _service = AppServices.maybeOf(context)?.location;
    _resolved = true;
  }

  Future<void> _requestAccess() async {
    final service = _service;
    if (service == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _requesting = true;
      _failure = null;
    });
    final access = await service.requestAccess();
    if (!mounted) return;
    if (access == LocationAccess.granted) {
      await service.currentLocation();
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _requesting = false;
      _failure = access;
    });
  }

  String _failureMessage(bool isAm, LocationAccess access) {
    switch (access) {
      case LocationAccess.denied:
        return isAm
            ? 'የአካባቢ ፈቃድ አልተሰጠም። እንደገና መሞከር ወይም ያለ አካባቢ መቀጠል ይችላሉ።'
            : 'Location permission was not granted. You can try again or '
                  'continue without it.';
      case LocationAccess.deniedForever:
        return isAm
            ? 'የአካባቢ ፈቃድ ተዘግቷል። በመሣሪያ ቅንብሮች ውስጥ ይፍቀዱ ወይም ያለ አካባቢ ይቀጥሉ።'
            : 'Location permission is blocked. Open device settings to allow '
                  'it, or continue without location.';
      case LocationAccess.serviceDisabled:
        return isAm
            ? 'የአካባቢ አገልግሎቶች በመሣሪያው ላይ ጠፍተዋል። በቅንብሮች ውስጥ ያብሩ ወይም ያለ አካባቢ ይቀጥሉ።'
            : 'Location services are turned off on this device. Turn them on '
                  'in Settings, or continue without location.';
      case LocationAccess.unavailable:
        return isAm
            ? 'አካባቢ በዚህ መሣሪያ ላይ አይገኝም። አሁንም በከተማ ወይም በክልል መፈለግ ይችላሉ።'
            : 'Location is not available on this device. You can still search '
                  'by city or region.';
      case LocationAccess.granted:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final isAm = _isAmharic(context);
    final failure = _failure;
    final showSettings =
        failure == LocationAccess.deniedForever ||
        failure == LocationAccess.serviceDisabled;
    String tr(String en, String am) => isAm ? am : en;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: tr('Location access', 'የአካባቢ መዳረሻ'),
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: tr('Back', 'ተመለስ'),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s24,
                  Space.s20,
                  Space.s24,
                  Space.s32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  borderRadius: Radii.full,
                ),
                child: Icon(
                  Icons.location_on,
                  size: 36,
                  color: c.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: Space.s20),
            Text(
              tr('Find hospitals near you', 'በአቅራቢያዎ ያሉ ሆስፒታሎችን ያግኙ'),
              textAlign: TextAlign.center,
              style: t.headlineSmall,
            ),
            const SizedBox(height: Space.s8),
            Text(
              tr(
                'Allowing location access helps MediConnect Ethiopia show nearby hospitals, accurate distances, and directions from where you are.',
                'የአካባቢ መዳረሻ መፍቀድ MediConnect Ethiopia በአቅራቢያዎ ያሉ ሆስፒታሎችን፣ ትክክለኛ ርቀቶችን እና ከእርስዎ አካባቢ የሚጀምሩ አቅጣጫዎችን እንዲያሳይ ይረዳል።',
              ),
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s24),
            _PermissionReason(
              icon: Icons.near_me,
              text: tr(
                'Discover nearby hospitals and clinics in your sub-city or region.',
                'በክፍለ ከተማዎ ወይም በክልልዎ ያሉ በአቅራቢያ ሆስፒታሎችን እና ክሊኒኮችን ያግኙ።',
              ),
            ),
            const SizedBox(height: Space.s16),
            _PermissionReason(
              icon: Icons.search,
              text: tr(
                'You can always search manually by hospital name or city without location access.',
                'ያለ የአካባቢ መዳረሻ በሆስፒታል ስም ወይም በከተማ ሁልጊዜ በእጅ መፈለግ ይችላሉ።',
              ),
            ),
            const SizedBox(height: Space.s16),
            _PermissionReason(
              icon: Icons.settings,
              text: tr(
                'You can change location permission anytime in your Android device settings.',
                'የአካባቢ ፈቃድን በማንኛውም ጊዜ በAndroid መሣሪያዎ ቅንብሮች ውስጥ መቀየር ይችላሉ።',
              ),
            ),
            if (failure != null) ...[
              const SizedBox(height: Space.s16),
              Semantics(
                container: true,
                liveRegion: true,
                label: _failureMessage(isAm, failure),
                child: StitchCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Icon(
                          Icons.info_outline,
                          size: 20,
                          color: c.warning,
                        ),
                      ),
                      const SizedBox(width: Space.s12),
                      Expanded(
                        child: Text(
                          _failureMessage(isAm, failure),
                          style: t.bodyMedium?.copyWith(color: c.text1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: Space.s32),
            FilledButton.icon(
              onPressed: _requesting ? null : _requestAccess,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              icon: _requesting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _requesting
                    ? tr('Requesting access…', 'መዳረሻ በመጠየቅ ላይ…')
                    : tr('Allow location access', 'የአካባቢ መዳረሻ ፍቀድ'),
              ),
            ),
            if (showSettings) ...[
              const SizedBox(height: Space.s8),
              OutlinedButton.icon(
                onPressed: () => _service?.openSettings(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                ),
                icon: const Icon(Icons.settings_outlined),
                label: Text(tr('Open device settings', 'የመሣሪያ ቅንብሮችን ክፈት')),
              ),
            ],
            const SizedBox(height: Space.s8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: Text(tr('Continue without location', 'ያለ አካባቢ ቀጥል')),
            ),
            const SizedBox(height: Space.s16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 16, color: c.text3),
                const SizedBox(width: Space.s4),
                Flexible(
                  child: Text(
                    tr(
                      'MediConnect Ethiopia · Patient privacy protected',
                      'MediConnect Ethiopia · የታካሚ ግላዊነት የተጠበቀ',
                    ),
                    textAlign: TextAlign.center,
                    style: t.bodySmall?.copyWith(color: c.text3),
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

class _PermissionReason extends StatelessWidget {
  const _PermissionReason({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return StitchCard(
      padding: const EdgeInsets.all(Space.s16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 20, color: c.brand)),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(text, style: t.bodyMedium?.copyWith(color: c.text1)),
          ),
        ],
      ),
    );
  }
}

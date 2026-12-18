import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
import '../../../core/services/location_service.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';

AppStrings _strings(BuildContext context) {
  try {
    return AppStrings(context.watch<AppSettingsCubit>().state.language);
  } catch (_) {
    return AppStrings(AppLanguage.en);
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

  String _failureMessage(AppStrings s, LocationAccess access) {
    switch (access) {
      case LocationAccess.denied:
        return s.pick(
          en: 'Location permission was not granted. You can try again or continue without it.',
          am: 'የአካባቢ ፈቃድ አልተሰጠም። እንደገና መሞከር ወይም ያለ አካባቢ መቀጠል ይችላሉ።',
          om: 'Hayyamni bakkaa hin kennamne. Irra deebi\'aa yaalaa ykn isa malee itti fufaa.',
          ti: 'ፍቓድ ቦታ ኣይተዋህበን። ደጊምኩም ክትፍትኑ ወይ ብዘይ ንሱ ክትቅጽሉ ትኽእሉ።',
        );
      case LocationAccess.deniedForever:
        return s.pick(
          en: 'Location permission is blocked. Open device settings to allow it, or continue without location.',
          am: 'የአካባቢ ፈቃድ ተዘግቷል። በመሣሪያ ቅንብሮች ውስጥ ይፍቀዱ ወይም ያለ አካባቢ ይቀጥሉ።',
          om: 'Hayyamni bakkaa cufameera. Hayyamuuf qindaa\'ina meeshaa banaa ykn bakka malee itti fufaa.',
          ti: 'ፍቓድ ቦታ ተዓጽዩ ኣሎ። ንምፍቃድ ኣብ ቅጥዕታት መሳርሒ ክፈቱ ወይ ብዘይ ቦታ ቀጽሉ።',
        );
      case LocationAccess.serviceDisabled:
        return s.pick(
          en: 'Location services are turned off on this device. Turn them on in Settings, or continue without location.',
          am: 'የአካባቢ አገልግሎቶች በመሣሪያው ላይ ጠፍተዋል። በቅንብሮች ውስጥ ያብሩ ወይም ያለ አካባቢ ይቀጥሉ።',
          om: 'Tajaajilli bakkaa meeshaa kana irratti cufameera. Qindaa\'ina keessatti banaa ykn bakka malee itti fufaa.',
          ti: 'ኣገልግሎት ቦታ ኣብዚ መሳርሒ ተዓጽዩ ኣሎ። ኣብ ቅጥዕታት ክፈቱ ወይ ብዘይ ቦታ ቀጽሉ።',
        );
      case LocationAccess.unavailable:
        return s.pick(
          en: 'Location is not available on this device. You can still search by city or region.',
          am: 'አካባቢ በዚህ መሣሪያ ላይ አይገኝም። አሁንም በከተማ ወይም በክልል መፈለግ ይችላሉ።',
          om: 'Bakki meeshaa kana irratti hin argamu. Ammas magaalaa ykn naannoon barbaaduu dandeessu.',
          ti: 'ቦታ ኣብዚ መሳርሒ ኣይርከብን። ሕጂውን ብከተማ ወይ ክልል ክትደልዩ ትኽእሉ።',
        );
      case LocationAccess.granted:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final s = _strings(context);
    final failure = _failure;
    final showSettings =
        failure == LocationAccess.deniedForever ||
        failure == LocationAccess.serviceDisabled;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: s.pick(
              en: 'Location access',
              am: 'የአካባቢ መዳረሻ',
              om: 'Hayyama bakkaa',
              ti: 'ፍቓድ ቦታ',
            ),
            onBack: () => Navigator.of(context).maybePop(),
            backTooltip: s.t('Back'),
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
              s.pick(
                en: 'Find hospitals near you',
                am: 'በአቅራቢያዎ ያሉ ሆስፒታሎችን ያግኙ',
                om: 'Hospitaalota dhiyoo keessan jiran argadhaa',
                ti: 'ኣብ ከባቢኹም ዘለዉ ሆስፒታላት ርኸቡ',
              ),
              textAlign: TextAlign.center,
              style: t.headlineSmall,
            ),
            const SizedBox(height: Space.s8),
            Text(
              s.pick(
                en: 'Allowing location access helps MediConnect Ethiopia show nearby hospitals, accurate distances, and directions from where you are.',
                am: 'የአካባቢ መዳረሻ መፍቀድ MediConnect Ethiopia በአቅራቢያዎ ያሉ ሆስፒታሎችን፣ ትክክለኛ ርቀቶችን እና ከእርስዎ አካባቢ የሚጀምሩ አቅጣጫዎችን እንዲያሳይ ይረዳል።',
                om: 'Hayyama bakkaa kennuun MediConnect Ethiopia hospitaalota dhiyoo, fageenya sirrii fi kallattii bakka jirtan irraa agarsiisuuf gargaara.',
                ti: 'ፍቓድ ቦታ ምሃብ MediConnect Ethiopia ኣብ ከባቢኹም ዘለዉ ሆስፒታላት፣ ትኽክለኛ ርሕቀትን ኣንፈትን ንምርኣይ ይሕግዝ።',
              ),
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: c.text2),
            ),
            const SizedBox(height: Space.s24),
            _PermissionReason(
              icon: Icons.near_me,
              text: s.pick(
                en: 'Discover nearby hospitals and clinics in your sub-city or region.',
                am: 'በክፍለ ከተማዎ ወይም በክልልዎ ያሉ በአቅራቢያ ሆስፒታሎችን እና ክሊኒኮችን ያግኙ።',
                om: 'Hospitaalotaa fi kilinikoota dhiyoo kutaa magaalaa ykn naannoo keessanii argadhaa.',
                ti: 'ኣብ ክፍለ ከተማኹም ወይ ክልልኩም ዘለዉ ሆስፒታላትን ክሊኒካትን ርኸቡ።',
              ),
            ),
            const SizedBox(height: Space.s16),
            _PermissionReason(
              icon: Icons.search,
              text: s.pick(
                en: 'You can always search manually by hospital name or city without location access.',
                am: 'ያለ የአካባቢ መዳረሻ በሆስፒታል ስም ወይም በከተማ ሁልጊዜ በእጅ መፈለግ ይችላሉ።',
                om: 'Hayyama bakkaa malee maqaa hospitaalaa ykn magaalaatiin yeroo hundaa barbaaduu dandeessu.',
                ti: 'ብዘይ ፍቓድ ቦታ ብስም ሆስፒታል ወይ ከተማ ኩሉ ግዜ ክትደልዩ ትኽእሉ።',
              ),
            ),
            const SizedBox(height: Space.s16),
            _PermissionReason(
              icon: Icons.settings,
              text: s.pick(
                en: 'You can change location permission anytime in your Android device settings.',
                am: 'የአካባቢ ፈቃድን በማንኛውም ጊዜ በAndroid መሣሪያዎ ቅንብሮች ውስጥ መቀየር ይችላሉ።',
                om: 'Hayyama bakkaa yeroo barbaaddan qindaa\'ina meeshaa Android keessaniitti jijjiiruu dandeessu.',
                ti: 'ፍቓድ ቦታ ኣብ ዝኾነ ግዜ ኣብ ቅጥዕታት መሳርሒ Android ክትቅይርዎ ትኽእሉ።',
              ),
            ),
            if (failure != null) ...[
              const SizedBox(height: Space.s16),
              Semantics(
                container: true,
                liveRegion: true,
                label: _failureMessage(s, failure),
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
                          _failureMessage(s, failure),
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
                    ? s.pick(
                        en: 'Requesting access…',
                        am: 'መዳረሻ በመጠየቅ ላይ…',
                        om: 'Hayyama gaafachaa jira…',
                        ti: 'ፍቓድ ይሓትት ኣሎ…',
                      )
                    : s.pick(
                        en: 'Allow location access',
                        am: 'የአካባቢ መዳረሻ ፍቀድ',
                        om: 'Hayyama bakkaa eeyyami',
                        ti: 'ፍቓድ ቦታ ፍቐድ',
                      ),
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
                label: Text(
                  s.pick(
                    en: 'Open device settings',
                    am: 'የመሣሪያ ቅንብሮችን ክፈት',
                    om: 'Qindaa\'ina meeshaa bani',
                    ti: 'ቅጥዕታት መሳርሒ ክፈት',
                  ),
                ),
              ),
            ],
            const SizedBox(height: Space.s8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: Text(
                s.pick(
                  en: 'Continue without location',
                  am: 'ያለ አካባቢ ቀጥል',
                  om: 'Bakka malee itti fufi',
                  ti: 'ብዘይ ቦታ ቀጽል',
                ),
              ),
            ),
            const SizedBox(height: Space.s16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 16, color: c.text3),
                const SizedBox(width: Space.s4),
                Flexible(
                  child: Text(
                    s.pick(
                      en: 'MediConnect Ethiopia · Patient privacy protected',
                      am: 'MediConnect Ethiopia · የታካሚ ግላዊነት የተጠበቀ',
                      om: 'MediConnect Ethiopia · Iccitiin dhukkubsataa eegamaadha',
                      ti: 'MediConnect Ethiopia · ብሕትውና ሕሙማት ዝተሓለወ',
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

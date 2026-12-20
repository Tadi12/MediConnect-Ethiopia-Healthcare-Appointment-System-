import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/services/app_services.dart';
import 'package:mediconnect_mobile/core/services/location_service.dart';
import 'package:mediconnect_mobile/core/services/voice_input_service.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/auth/presentation/voice_assistance_screen.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/directions_screen.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/location_permission_screen.dart';

const _facility = FacilitySummary(
  facilityId: 'f1',
  name: 'Black Lion Specialized Hospital',
  facilityType: 'Public Referral Hospital',
  city: 'Addis Ababa',
  subCity: 'Lideta',
  address: 'Churchill Avenue, Lideta Sub-City',
  approvalPolicy: 'MANUAL',
  averageRating: 4.8,
  latitude: 9.0205,
  longitude: 38.7495,
  distanceKm: 1.4,
  services: 'Cardiology, Neurology, 24/7 Emergency',
);

class _FakeLocationService implements LocationService {
  _FakeLocationService({this.access = LocationAccess.granted});

  LocationAccess access;
  DeviceLocation? position = const DeviceLocation(
    latitude: 9.0305,
    longitude: 38.7495,
  );
  int settingsOpened = 0;

  @override
  Future<LocationAccess> requestAccess() async => access;

  @override
  Future<DeviceLocation?> currentLocation() async => position;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class _FakeVoiceInput implements VoiceInputService {
  bool available = true;
  String? localeId;
  VoicePartialCallback? onPartial;
  VoiceFinalCallback? onFinal;
  VoiceErrorCallback? onError;
  VoiceDoneCallback? onDone;
  bool cancelled = false;

  @override
  Future<bool> initialize({required String localeId}) async {
    this.localeId = localeId;
    return available;
  }

  @override
  Future<void> listen({
    required VoicePartialCallback onPartial,
    required VoiceFinalCallback onFinal,
    required VoiceErrorCallback onError,
    required VoiceDoneCallback onDone,
  }) async {
    this.onPartial = onPartial;
    this.onFinal = onFinal;
    this.onError = onError;
    this.onDone = onDone;
  }

  @override
  Future<void> stop() async {
    onDone?.call();
  }

  @override
  Future<void> cancel() async {
    cancelled = true;
  }
}

Widget _withServices({
  required Widget home,
  required AppSettingsCubit settings,
  VoiceInputService? voiceInput,
  LocationService? location,
}) {
  return AppServices(
    voiceInput: voiceInput ?? _FakeVoiceInput(),
    location: location ?? _FakeLocationService(),
    child: BlocProvider.value(
      value: settings,
      child: MaterialApp(theme: AppTheme.light, home: home),
    ),
  );
}

void main() {
  testWidgets('voice screen listens through the device recognizer', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit()..setVoiceAssistance(true);
    addTearDown(settings.close);
    final voice = _FakeVoiceInput();

    await tester.pumpWidget(
      _withServices(
        home: const VoiceAssistanceScreen(),
        settings: settings,
        voiceInput: voice,
      ),
    );

    await tester.tap(find.bySemanticsLabel('Start a voice command'));
    await tester.pump();
    expect(voice.localeId, 'en_US');

    voice.onPartial?.call('Find hospitals');
    await tester.pump();
    voice.onFinal?.call('Find hospitals near me');
    await tester.pump();

    expect(find.text('Processing voice command'), findsOneWidget);
    expect(find.text('Recognizing "Find hospitals near me".'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('Command completed'), findsOneWidget);
  });

  testWidgets('voice screen reports an unavailable recognizer honestly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit()..setVoiceAssistance(true);
    addTearDown(settings.close);
    final voice = _FakeVoiceInput()..available = false;

    await tester.pumpWidget(
      _withServices(
        home: const VoiceAssistanceScreen(),
        settings: settings,
        voiceInput: voice,
      ),
    );

    await tester.tap(find.bySemanticsLabel('Start a voice command'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Microphone unavailable'), findsOneWidget);
  });

  testWidgets('permission screen reports a granted device permission', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    addTearDown(settings.close);
    final location = _FakeLocationService();
    bool? result;

    await tester.pumpWidget(
      _withServices(
        settings: settings,
        location: location,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const LocationPermissionScreen(),
                    ),
                  );
                },
                child: const Text('Open permission'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open permission'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Allow location access'), 200);
    await tester.ensureVisible(find.text('Allow location access'));
    await tester.tap(find.text('Allow location access'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });

  testWidgets('permission screen keeps the rationale when access is denied', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    addTearDown(settings.close);
    final location = _FakeLocationService(access: LocationAccess.denied);

    await tester.pumpWidget(
      _withServices(
        home: const LocationPermissionScreen(),
        settings: settings,
        location: location,
      ),
    );

    await tester.scrollUntilVisible(find.text('Allow location access'), 200);
    await tester.ensureVisible(find.text('Allow location access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow location access'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Location permission was not granted. You can try again or '
        'continue without it.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Location access', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('permission screen offers device settings when blocked', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    addTearDown(settings.close);
    final location = _FakeLocationService(access: LocationAccess.deniedForever);

    await tester.pumpWidget(
      _withServices(
        home: const LocationPermissionScreen(),
        settings: settings,
        location: location,
      ),
    );

    await tester.scrollUntilVisible(find.text('Allow location access'), 200);
    await tester.ensureVisible(find.text('Allow location access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow location access'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Open device settings'), 200);
    await tester.ensureVisible(find.text('Open device settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open device settings'));
    await tester.pumpAndSettle();

    expect(location.settingsOpened, 1);
  });

  testWidgets('directions show a straight-line distance from real position', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    addTearDown(settings.close);
    final location = _FakeLocationService();

    await tester.pumpWidget(
      _withServices(
        settings: settings,
        location: location,
        home: const DirectionsScreen(
          facility: _facility,
          enableMapTiles: false,
        ),
      ),
    );

    await tester.scrollUntilVisible(find.text('Use location'), 200);
    await tester.ensureVisible(find.text('Use location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use location'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Allow location access'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Allow location access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow location access'));
    await tester.pumpAndSettle();

    expect(
      find.text('Current location · 1.1 km straight line'),
      findsOneWidget,
    );
    expect(find.text('Travel time'), findsOneWidget);
    expect(find.text('Route data unavailable'), findsOneWidget);
  });
}

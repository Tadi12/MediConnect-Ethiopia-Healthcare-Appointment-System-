import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/discovery/data/discovery_api_client.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/directions_screen.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/discovery_bloc.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/discovery_screen.dart';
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

class _FakeDiscoveryApi implements DiscoveryGateway {
  @override
  Future<List<FacilitySummary>> listFacilities({String? query}) async => const [
    _facility,
    FacilitySummary(
      facilityId: 'f2',
      name: "St. Paul's Hospital",
      facilityType: 'Public Hospital',
      city: 'Addis Ababa',
      subCity: 'Gulele',
      address: 'Swaziland Street',
      approvalPolicy: 'MANUAL',
      averageRating: 4.5,
      distanceKm: 3.1,
      services: 'Pediatrics, Maternity, Diagnostic Lab',
    ),
  ];

  @override
  Future<List<DoctorSummary>> listDoctors({
    String? facilityId,
    String? query,
  }) async => const [];
}

void main() {
  testWidgets('DirectionsScreen keeps route states honest', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const DirectionsScreen(
          facility: _facility,
          enableMapTiles: false,
        ),
      ),
    );

    expect(find.text('Hospital Directions'), findsOneWidget);
    expect(find.text('Route data unavailable'), findsOneWidget);
    expect(find.text('1.4 km (straight line)'), findsOneWidget);
    expect(find.text('Travel time'), findsOneWidget);
    expect(find.text('Unavailable without live routing'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Refresh route'), 200);
    await tester.ensureVisible(find.text('Refresh route'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Refresh route'));
    await tester.pump();

    expect(find.text('Calculating route'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.text('Route data unavailable'), findsOneWidget);
  });

  testWidgets('LocationPermissionScreen reports the chosen outcome', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final results = <bool?>[];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  final result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const LocationPermissionScreen(),
                    ),
                  );
                  results.add(result);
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
    expect(find.text('Find hospitals near you'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Continue without location'),
      200,
    );
    await tester.ensureVisible(find.text('Continue without location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue without location'));
    await tester.pumpAndSettle();
    expect(results, [false]);

    await tester.tap(find.text('Open permission'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Allow location access'), 200);
    await tester.ensureVisible(find.text('Allow location access'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow location access'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
  });

  testWidgets('DiscoveryScreen opens directions and the accessible map view', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    final discovery = DiscoveryBloc(api: _FakeDiscoveryApi())
      ..add(const DiscoveryLoadRequested());
    addTearDown(discovery.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: discovery),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: DiscoveryScreen(
                onSelectDoctor: (_, _) {},
                enableMapTiles: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nearby facilities'), findsOneWidget);
    expect(find.textContaining('1.4 km away'), findsOneWidget);
    expect(find.textContaining('3.1 km away'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Directions').first,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Directions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Directions').first);
    await tester.pumpAndSettle();

    expect(find.text('Hospital Directions'), findsOneWidget);
    expect(find.text('Route data unavailable'), findsOneWidget);
    expect(find.text('Copy Google Maps link'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byTooltip('Map view'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byTooltip('Map view'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Map view'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Illustrative map preview. Tap a marker to preview a hospital.',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('Black Lion Specialized Hospital'), findsWidgets);
    expect(
      find.text('Black Lion Specialized Hospital'),
      findsWidgets,
    );

    await tester.scrollUntilVisible(
      find.text('Book appointment'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Book appointment'));
    await tester.pumpAndSettle();
    expect(find.text('Book appointment'), findsOneWidget);
    expect(find.text('Directions'), findsOneWidget);
  });

  testWidgets('Directions and permission screens follow Amharic', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit()..toggleLanguage();
    addTearDown(settings.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DirectionsScreen(
            facility: _facility,
            enableMapTiles: false,
          ),
        ),
      ),
    );

    expect(find.text('የሆስፒታል አቅጣጫዎች'), findsOneWidget);
    expect(find.text('የመንገድ መረጃ አይገኝም'), findsOneWidget);
    expect(find.text('የGoogle Maps አገናኝ ቅዳ'), findsOneWidget);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const LocationPermissionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('የአካባቢ መዳረሻ'), findsOneWidget);
    expect(find.text('ያለ አካባቢ ቀጥል'), findsOneWidget);
  });

  testWidgets('DiscoveryScreen shows the location-off panel with city search', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    final discovery = DiscoveryBloc(api: _FakeDiscoveryApi())
      ..add(const DiscoveryLoadRequested());
    addTearDown(discovery.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: discovery),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: DiscoveryScreen(
                onSelectDoctor: (_, _) {},
                enableMapTiles: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Find hospitals near me'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Continue without location'),
      200,
    );
    await tester.ensureVisible(find.text('Continue without location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue without location'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Location access off'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Location access off'));
    await tester.pumpAndSettle();
    expect(find.text('Location access off'), findsOneWidget);
    expect(find.text('Try granting permission again'), findsOneWidget);

    await tester.ensureVisible(find.text('Addis Ababa').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Addis Ababa').last);
    await tester.pumpAndSettle();
    expect(find.text('Location access off'), findsNothing);
  });

  testWidgets('DiscoveryScreen greets the patient by name', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = AppSettingsCubit();
    final discovery = DiscoveryBloc(api: _FakeDiscoveryApi())
      ..add(const DiscoveryLoadRequested());
    addTearDown(settings.close);
    addTearDown(discovery.close);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settings),
          BlocProvider.value(value: discovery),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SafeArea(
              child: DiscoveryScreen(
                onSelectDoctor: (_, _) {},
                enableMapTiles: false,
                patientName: 'Selam',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining(', Selam'), findsOneWidget);
    expect(find.text('Explore facilities'), findsOneWidget);
  });
}

import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/register_facility_screen.dart';
import 'package:mediconnect_mobile/features/discovery/presentation/system_admin_facility_details_screen.dart';

void main() {
  testWidgets('system admin facility details renders inside the app shell', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/overview')) {
        return http.Response(
          jsonEncode({
            'facility': {
              'facilityId': 'fac-1',
              'name': 'Bole Health Center',
              'facilityType': 'Health Center',
              'city': 'Addis Ababa',
              'address': 'Bole, Addis Ababa',
              'region': 'Addis Ababa',
              'verificationStatus': 'VERIFIED',
              'isActive': true,
            },
            'activeDoctorCount': 6,
            'activeDepartmentCount': 2,
            'receptionDeskCount': 3,
            'monthlyVisits': 124,
            'monthlyBookings': 160,
            'approvalRatePct': 77.5,
            'facilityAdmin': {
              'fullName': 'Hanna Tesfaye',
              'title': 'Facility Administrator',
              'email': 'hanna@example.com',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({
          'items': [
            {
              'name': 'Outpatient',
              'isActive': true,
              'doctorCount': 4,
              'dailySlots': 32,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final settings = AppSettingsCubit();
    addTearDown(settings.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.light,
          home: SystemAdminFacilityDetailsScreen(
            accessToken: 'token',
            facilityId: 'fac-1',
            client: client,
            baseUrl: 'https://api.example.com/api/v1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Facility Details'), findsOneWidget);
    expect(find.text('Bole Health Center'), findsOneWidget);
    expect(find.text('Outpatient'), findsOneWidget);
  });

  testWidgets('register facility wizard renders inside the app shell', (
    tester,
  ) async {
    final settings = AppSettingsCubit();
    addTearDown(settings.close);

    await tester.pumpWidget(
      BlocProvider.value(
        value: settings,
        child: MaterialApp(
          theme: AppTheme.light,
          home: RegisterFacilityScreen(
            accessToken: 'token',
            baseUrl: 'https://api.example.com/api/v1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Register New Facility'), findsOneWidget);
  });
}

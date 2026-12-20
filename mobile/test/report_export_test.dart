import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/stitch_widgets.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/reports/data/report_api_client.dart';
import 'package:mediconnect_mobile/features/reports/presentation/facility_reports_screen.dart';

class _FakeReportGateway implements ReportGateway {
  final List<String> requestedFormats = [];

  @override
  Future<FacilityReportSummary> getFacilitySummary({
    required String accessToken,
    required String facilityId,
    String? fromDate,
    String? toDate,
  }) async {
    return FacilityReportSummary(
      facilityId: facilityId,
      totalBookings: 12,
      confirmedCount: 8,
      checkedInCount: 2,
      completedCount: 6,
      missedCount: 1,
      cancelledCount: 1,
      approvalRatePct: 80.0,
      checkInRatePct: 75.0,
      noShowRatePct: 8.3,
    );
  }

  @override
  Future<String> exportReport({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async => 'metric,value\ntotal,12';

  @override
  Future<ReportExportFile> exportReportFile({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async {
    requestedFormats.add(format);
    if (format == 'pdf') {
      return ReportExportFile(
        bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 fake')),
        filename: 'facility-report-$facilityId.pdf',
        contentType: 'application/pdf',
      );
    }
    return ReportExportFile(
      bytes: Uint8List.fromList(utf8.encode('metric,value\ntotal,12')),
      filename: 'facility-report-$facilityId.csv',
      contentType: 'text/csv',
    );
  }
}

void main() {
  testWidgets(
    'FacilityReportsScreen exports PDF and CSV files and invokes file opener',
    (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final api = _FakeReportGateway();
      final openedFiles = <ReportExportFile>[];
      final settings = AppSettingsCubit();
      addTearDown(settings.close);

      await tester.pumpWidget(
        BlocProvider.value(
          value: settings,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: FacilityReportsScreen(
                accessToken: 'token',
                facilityId: 'fac-1',
                api: api,
                onOpenExportedFile: (file) async {
                  openedFiles.add(file);
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Export PDF'), findsOneWidget);
      expect(find.text('Export CSV'), findsOneWidget);

      await tester.tap(find.text('Export PDF'));
      await tester.pumpAndSettle();

      expect(api.requestedFormats, ['pdf']);
      expect(openedFiles.single.filename, 'facility-report-fac-1.pdf');
      expect(
        find.textContaining(allowBreaks('Saved facility-report-fac-1.pdf')),
        findsOneWidget,
      );

      await tester.tap(find.text('Export CSV'));
      await tester.pumpAndSettle();

      expect(api.requestedFormats, ['pdf', 'csv']);
      expect(openedFiles.last.filename, 'facility-report-fac-1.csv');
      expect(
        find.textContaining(allowBreaks('Saved facility-report-fac-1.csv')),
        findsOneWidget,
      );
    },
  );
}

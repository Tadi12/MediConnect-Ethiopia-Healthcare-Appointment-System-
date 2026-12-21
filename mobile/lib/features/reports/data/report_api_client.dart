import 'dart:convert';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class FacilityReportSummary extends Equatable {
  const FacilityReportSummary({
    required this.facilityId,
    required this.totalBookings,
    required this.confirmedCount,
    required this.checkedInCount,
    required this.completedCount,
    required this.missedCount,
    required this.cancelledCount,
    required this.approvalRatePct,
    required this.checkInRatePct,
    required this.noShowRatePct,
    this.departmentBreakdown = const [],
  });

  final String facilityId;
  final int totalBookings;
  final int confirmedCount;
  final int checkedInCount;
  final int completedCount;
  final int missedCount;
  final int cancelledCount;
  final double approvalRatePct;
  final double checkInRatePct;
  final double noShowRatePct;
  final List<FacilityDepartmentReport> departmentBreakdown;

  factory FacilityReportSummary.fromJson(Map<String, dynamic> json) {
    return FacilityReportSummary(
      facilityId: json['facilityId'] as String,
      totalBookings: (json['totalBookings'] as num).toInt(),
      confirmedCount: (json['confirmedCount'] as num).toInt(),
      checkedInCount: (json['checkedInCount'] as num).toInt(),
      completedCount: (json['completedCount'] as num).toInt(),
      missedCount: (json['missedCount'] as num).toInt(),
      cancelledCount: (json['cancelledCount'] as num).toInt(),
      approvalRatePct: (json['approvalRatePct'] as num).toDouble(),
      checkInRatePct: (json['checkInRatePct'] as num).toDouble(),
      noShowRatePct: (json['noShowRatePct'] as num).toDouble(),
      departmentBreakdown: ((json['departmentBreakdown'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FacilityDepartmentReport.fromJson)
          .toList(growable: false),
    );
  }

  @override
  List<Object?> get props => [
    facilityId,
    totalBookings,
    confirmedCount,
    checkedInCount,
    completedCount,
    missedCount,
    cancelledCount,
    approvalRatePct,
    checkInRatePct,
    noShowRatePct,
    departmentBreakdown,
  ];
}

class FacilityDepartmentReport extends Equatable {
  const FacilityDepartmentReport({
    required this.name,
    required this.appointmentCount,
  });
  final String name;
  final int appointmentCount;

  factory FacilityDepartmentReport.fromJson(Map<String, dynamic> json) =>
      FacilityDepartmentReport(
        name: json['name'] as String,
        appointmentCount: (json['appointmentCount'] as num).toInt(),
      );

  @override
  List<Object?> get props => [name, appointmentCount];
}

class ReportExportFile {
  const ReportExportFile({
    required this.bytes,
    required this.filename,
    required this.contentType,
  });

  final Uint8List bytes;
  final String filename;
  final String contentType;
}

abstract class ReportGateway {
  Future<FacilityReportSummary> getFacilitySummary({
    required String accessToken,
    required String facilityId,
    String? fromDate,
    String? toDate,
  });

  Future<String> exportReport({
    required String accessToken,
    required String facilityId,
    required String format, // 'csv' | 'pdf'
    String? fromDate,
    String? toDate,
  });

  Future<ReportExportFile> exportReportFile({
    required String accessToken,
    required String facilityId,
    required String format, // 'csv' | 'pdf'
    String? fromDate,
    String? toDate,
  });
}

class ReportApiClient implements ReportGateway {
  ReportApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<FacilityReportSummary> getFacilitySummary({
    required String accessToken,
    required String facilityId,
    String? fromDate,
    String? toDate,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reports/facility/$facilityId/summary')
          .replace(queryParameters: {'from': ?fromDate, 'to': ?toDate}),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      String message = 'Could not load facility analytics.';
      try {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) {
          message = (data['error'] as String?) ??
              (data['message'] as String?) ??
              message;
        }
      } catch (_) {
        // Non-JSON response.
      }
      throw Exception(message);
    }
    return FacilityReportSummary.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  @override
  Future<String> exportReport({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reports/facility/$facilityId/export').replace(
        queryParameters: {'format': format, 'from': ?fromDate, 'to': ?toDate},
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      String message = 'Could not export $format report.';
      try {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) {
          message = (data['error'] as String?) ??
              (data['message'] as String?) ??
              message;
        }
      } catch (_) {
        // Non-JSON response.
      }
      throw Exception(message);
    }
    return res.body;
  }

  @override
  Future<ReportExportFile> exportReportFile({
    required String accessToken,
    required String facilityId,
    required String format,
    String? fromDate,
    String? toDate,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reports/facility/$facilityId/export').replace(
        queryParameters: {'format': format, 'from': ?fromDate, 'to': ?toDate},
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      String message = 'Could not export $format report.';
      try {
        final data = jsonDecode(res.body);
        if (data is Map<String, dynamic>) {
          message = (data['error'] as String?) ??
              (data['message'] as String?) ??
              message;
        }
      } catch (_) {
        // Non-JSON response.
      }
      throw Exception(message);
    }
    final disposition = res.headers['content-disposition'] ?? '';
    final match = RegExp(r'filename="?([^";]+)"?').firstMatch(disposition);
    final filename =
        match?.group(1) ?? 'facility-report-$facilityId.$format';
    final contentType =
        res.headers['content-type'] ??
        (format == 'pdf' ? 'application/pdf' : 'text/csv');
    return ReportExportFile(
      bytes: res.bodyBytes,
      filename: filename,
      contentType: contentType,
    );
  }
}

import 'dart:convert';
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
      ];
}

abstract class ReportGateway {
  Future<FacilityReportSummary> getFacilitySummary({
    required String accessToken,
    required String facilityId,
  });

  Future<String> exportReport({
    required String accessToken,
    required String facilityId,
    required String format, // 'csv' | 'pdf'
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
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reports/facility/$facilityId/summary'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load facility analytics.');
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
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reports/facility/$facilityId/export')
          .replace(queryParameters: {'format': format}),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not export $format report.');
    }
    return res.body;
  }
}

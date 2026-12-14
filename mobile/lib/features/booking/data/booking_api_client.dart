import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../domain/booking_models.dart';

abstract class BookingGateway {
  Future<List<TimeSlotItem>> getDoctorSlots({
    required String accessToken,
    required String doctorId,
    required String dateYmd,
  });

  Future<AppointmentItem> createAppointment({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    required String slotId,
    required String idempotencyKey,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  });

  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  });

  Future<AppointmentItem> cancelAppointment({
    required String accessToken,
    required String appointmentId,
  });

  Future<List<AppointmentItem>> getStaffQueue({required String accessToken});

  Future<List<AppointmentItem>> getDoctorQueue({required String accessToken}) =>
      getStaffQueue(accessToken: accessToken);

  Future<AppointmentItem> updateStatus({
    required String accessToken,
    required String appointmentId,
    required String status,
    String? rejectionReason,
    String? consultationSummary,
    String? followUpRecommendation,
  });

  Future<AppointmentItem> requestReschedule({
    required String accessToken,
    required String appointmentId,
    required String newSlotId,
  });

  Future<List<RescheduleRequestItem>> listPendingRescheduleRequestsForDoctor({
    required String accessToken,
  });

  Future<void> approveRescheduleRequest({
    required String accessToken,
    required String requestId,
  });

  Future<void> rejectRescheduleRequest({
    required String accessToken,
    required String requestId,
    required String rejectionReason,
  });

  Future<void> submitReview({
    required String accessToken,
    required String appointmentId,
    required int rating,
    String? comment,
  });
}

class BookingApiClient implements BookingGateway {
  BookingApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<List<TimeSlotItem>> getDoctorSlots({
    required String accessToken,
    required String doctorId,
    required String dateYmd,
  }) async {
    final uri = Uri.parse('$_baseUrl/doctors/$doctorId/slots')
        .replace(queryParameters: {'date': dateYmd});
    final res = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load available slots.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['slots'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(TimeSlotItem.fromJson).toList();
  }

  @override
  Future<AppointmentItem> createAppointment({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    required String slotId,
    required String idempotencyKey,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/appointments'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'doctorId': doctorId,
        'facilityId': facilityId,
        'slotId': slotId,
        'idempotencyKey': idempotencyKey,
        'visitType': visitType,
        if (reasonForVisit != null && reasonForVisit.isNotEmpty)
          'reasonForVisit': reasonForVisit,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not book slot.');
    }
    return AppointmentItem.fromJson(data);
  }

  @override
  Future<List<AppointmentItem>> getMyAppointments({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/my'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load appointments.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(AppointmentItem.fromJson).toList();
  }

  @override
  Future<AppointmentItem> cancelAppointment({
    required String accessToken,
    required String appointmentId,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/appointments/$appointmentId/cancel'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not cancel booking.',
      );
    }
    return AppointmentItem.fromJson(data);
  }

  @override
  Future<List<AppointmentItem>> getStaffQueue({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/staff-queue'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load staff queue.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(AppointmentItem.fromJson).toList();
  }

  @override
  Future<List<AppointmentItem>> getDoctorQueue({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/doctor-queue'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load doctor appointments.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(AppointmentItem.fromJson).toList();
  }

  @override
  Future<AppointmentItem> updateStatus({
    required String accessToken,
    required String appointmentId,
    required String status,
    String? rejectionReason,
    String? consultationSummary,
    String? followUpRecommendation,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/appointments/$appointmentId/status'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'status': status,
        if (rejectionReason != null && rejectionReason.isNotEmpty)
          'rejectionReason': rejectionReason,
        if (consultationSummary != null && consultationSummary.isNotEmpty)
          'consultationSummary': consultationSummary,
        'followUpRecommendation': ?followUpRecommendation,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not update status.');
    }
    return AppointmentItem.fromJson(data);
  }

  @override
  Future<AppointmentItem> requestReschedule({
    required String accessToken,
    required String appointmentId,
    required String newSlotId,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/appointments/$appointmentId/reschedule-request'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({'newSlotId': newSlotId}),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not request reschedule.');
    }
    return AppointmentItem.fromJson(data);
  }

  @override
  Future<List<RescheduleRequestItem>> listPendingRescheduleRequestsForDoctor({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/reschedule-requests'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>?;
      throw Exception((data?['error'] as String?) ?? 'Could not load reschedule requests.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(RescheduleRequestItem.fromJson).toList();
  }

  @override
  Future<void> approveRescheduleRequest({
    required String accessToken,
    required String requestId,
  }) async {
    await _decideRescheduleRequest(
      accessToken: accessToken,
      requestId: requestId,
      status: 'Approved',
      rejectionReason: null,
    );
  }

  @override
  Future<void> rejectRescheduleRequest({
    required String accessToken,
    required String requestId,
    required String rejectionReason,
  }) async {
    await _decideRescheduleRequest(
      accessToken: accessToken,
      requestId: requestId,
      status: 'Rejected',
      rejectionReason: rejectionReason,
    );
  }

  Future<void> _decideRescheduleRequest({
    required String accessToken,
    required String requestId,
    required String status,
    String? rejectionReason,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/reschedule-requests/$requestId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'status': status,
        if (rejectionReason != null && rejectionReason.isNotEmpty)
          'rejectionReason': rejectionReason,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>?;
      throw Exception((data?['error'] as String?) ?? 'Could not update reschedule request.');
    }
  }

  @override
  Future<void> submitReview({
    required String accessToken,
    required String appointmentId,
    required int rating,
    String? comment,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/appointments/$appointmentId/reviews'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      }),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception((data['error'] as String?) ?? 'Could not submit review.');
    }
  }
}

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
    String? dependentId,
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

  Future<void> requestReschedule({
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

  Future<WaitlistEntryItem> joinWaitlist({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  });

  Future<List<WaitlistEntryItem>> getMyWaitlist({
    required String accessToken,
  });

  Future<AppointmentItem?> acceptWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  });

  Future<WaitlistEntryItem> declineWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  });

  Future<WaitlistEntryItem> leaveWaitlist({
    required String accessToken,
    required String waitlistId,
  });

  Future<List<DependentItem>> getMyDependents({
    required String accessToken,
  });

  Future<DependentItem> createDependent({
    required String accessToken,
    required String fullName,
    required String dateOfBirth,
    required String relationship,
    String? gender,
  });

  Future<void> deleteDependent({
    required String accessToken,
    required String dependentId,
  });

  Future<QueueStatusItem> getQueueStatus({
    required String accessToken,
    required String appointmentId,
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
    String? dependentId,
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
        if (dependentId != null && dependentId.isNotEmpty)
          'dependentId': dependentId,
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
  Future<void> requestReschedule({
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
    final data = res.body.isNotEmpty
        ? jsonDecode(res.body) as Map<String, dynamic>?
        : null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data?['error'] as String?) ?? 'Could not request reschedule.',
      );
    }
  }

  @override
  Future<List<RescheduleRequestItem>> listPendingRescheduleRequestsForDoctor({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/reschedule-requests'),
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
      Uri.parse('$_baseUrl/appointments/reschedule-requests/$requestId'),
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

  @override
  Future<WaitlistEntryItem> joinWaitlist({
    required String accessToken,
    required String doctorId,
    required String facilityId,
    String visitType = 'INITIAL',
    String? reasonForVisit,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/waitlist'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'doctorId': doctorId,
        'facilityId': facilityId,
        'visitType': visitType,
        if (reasonForVisit != null && reasonForVisit.isNotEmpty)
          'reasonForVisit': reasonForVisit,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not join waitlist.');
    }
    return WaitlistEntryItem.fromJson(data);
  }

  @override
  Future<List<WaitlistEntryItem>> getMyWaitlist({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/waitlist/my'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load waitlist entries.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(WaitlistEntryItem.fromJson).toList();
  }

  @override
  Future<AppointmentItem?> acceptWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/waitlist/$waitlistId/accept'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not accept waitlist offer.',
      );
    }
    final appt = data['appointment'];
    if (appt is Map<String, dynamic>) {
      return AppointmentItem.fromJson(appt);
    }
    return null;
  }

  @override
  Future<WaitlistEntryItem> declineWaitlistOffer({
    required String accessToken,
    required String waitlistId,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/waitlist/$waitlistId/decline'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not decline waitlist offer.',
      );
    }
    return WaitlistEntryItem.fromJson(data);
  }

  @override
  Future<WaitlistEntryItem> leaveWaitlist({
    required String accessToken,
    required String waitlistId,
  }) async {
    final res = await _client.delete(
      Uri.parse('$_baseUrl/waitlist/$waitlistId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not leave waitlist.',
      );
    }
    return WaitlistEntryItem.fromJson(data);
  }

  @override
  Future<List<DependentItem>> getMyDependents({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/dependents'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load family members.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final items = (data['items'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    return items.map(DependentItem.fromJson).toList();
  }

  @override
  Future<DependentItem> createDependent({
    required String accessToken,
    required String fullName,
    required String dateOfBirth,
    required String relationship,
    String? gender,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/dependents'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'fullName': fullName,
        'dateOfBirth': dateOfBirth,
        'relationship': relationship,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not add family member.',
      );
    }
    return DependentItem.fromJson(data);
  }

  @override
  Future<void> deleteDependent({
    required String accessToken,
    required String dependentId,
  }) async {
    final res = await _client.delete(
      Uri.parse('$_baseUrl/dependents/$dependentId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception(
        (data['error'] as String?) ?? 'Could not remove family member.',
      );
    }
  }

  @override
  Future<QueueStatusItem> getQueueStatus({
    required String accessToken,
    required String appointmentId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/$appointmentId/queue-status'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not load queue status.',
      );
    }
    return QueueStatusItem.fromJson(data);
  }
}

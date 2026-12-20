import '../domain/booking_models.dart';

/// New-architecture endpoints implemented by [BookingApiClient]. They are kept
/// in separate interfaces so existing gateway fakes stay compatible.
abstract class ReceptionGateway {
  Future<List<AppointmentItem>> listReceptionAppointments({
    required String accessToken,
    String? status,
  });

  Future<AppointmentItem> approveReceptionAppointment({
    required String accessToken,
    required String appointmentId,
  });

  Future<AppointmentItem> rejectReceptionAppointment({
    required String accessToken,
    required String appointmentId,
    required String rejectionReason,
  });

  Future<AppointmentItem> cancelReceptionAppointment({
    required String accessToken,
    required String appointmentId,
    required String reason,
  });

  Future<List<RescheduleRequestItem>> listReceptionRescheduleRequests({
    required String accessToken,
    String? status,
  });

  Future<Map<String, dynamic>> decideReceptionRescheduleRequest({
    required String accessToken,
    required String requestId,
    required String status,
    String? rejectionReason,
  });
}

abstract class DoctorConsultationGateway {
  Future<List<AppointmentItem>> getDoctorAppointments({
    required String accessToken,
  });

  Future<List<AppointmentItem>> getDoctorWaitingList({
    required String accessToken,
  });

  Future<AppointmentItem> startDoctorConsultation({
    required String accessToken,
    required String appointmentId,
  });

  Future<AppointmentItem> completeDoctorConsultation({
    required String accessToken,
    required String appointmentId,
    required String consultationSummary,
    String? followUpRecommendation,
  });
}

abstract class PatientAppointmentActionsGateway {
  Future<AppointmentItem> cancelAppointmentWithReason({
    required String accessToken,
    required String appointmentId,
    String? reason,
  });

  Future<Map<String, dynamic>> requestRescheduleWithReason({
    required String accessToken,
    required String appointmentId,
    required String newSlotId,
    String? reason,
  });
}

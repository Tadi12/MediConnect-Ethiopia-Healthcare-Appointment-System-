import 'package:equatable/equatable.dart';

class TimeSlotItem extends Equatable {
  const TimeSlotItem({
    required this.slotId,
    required this.startTimeEat,
    required this.endTimeEat,
    required this.status,
  });

  final String slotId;
  final String startTimeEat;
  final String endTimeEat;
  final String status;

  bool get isAvailable => status == 'AVAILABLE';

  factory TimeSlotItem.fromJson(Map<String, dynamic> json) {
    return TimeSlotItem(
      slotId: (json['slotId'] as String?) ?? '${json['startTimeEat']}',
      startTimeEat: json['startTimeEat'] as String,
      endTimeEat: json['endTimeEat'] as String,
      status: (json['status'] as String?) ?? 'AVAILABLE',
    );
  }

  @override
  List<Object?> get props => [slotId, startTimeEat, endTimeEat, status];
}

class RescheduleRequestItem extends Equatable {
  const RescheduleRequestItem({
    required this.requestId,
    required this.appointmentId,
    required this.referenceCode,
    required this.patientId,
    required this.patientName,
    required this.patientPhone,
    required this.status,
    required this.requestedAt,
    required this.newSlotStartUtc,
    required this.newSlotEndUtc,
    required this.oldSlotStartUtc,
    required this.oldSlotEndUtc,
    this.respondedAt,
    this.rejectionReason,
  });

  final String requestId;
  final String appointmentId;
  final String referenceCode;
  final String patientId;
  final String? patientName;
  final String? patientPhone;
  final String status;
  final DateTime requestedAt;
  final DateTime newSlotStartUtc;
  final DateTime newSlotEndUtc;
  final DateTime oldSlotStartUtc;
  final DateTime oldSlotEndUtc;
  final DateTime? respondedAt;
  final String? rejectionReason;

  factory RescheduleRequestItem.fromJson(Map<String, dynamic> json) {
    return RescheduleRequestItem(
      requestId: json['requestId'] as String,
      appointmentId: json['appointmentId'] as String,
      referenceCode: json['referenceCode'] as String,
      patientId: json['patientId'] as String,
      patientName: json['patientName'] as String?,
      patientPhone: json['patientPhone'] as String?,
      status: json['status'] as String,
      requestedAt: DateTime.parse(json['requestedAt'] as String),
      newSlotStartUtc: DateTime.parse(json['newSlotStartUtc'] as String),
      newSlotEndUtc: DateTime.parse(json['newSlotEndUtc'] as String),
      oldSlotStartUtc: DateTime.parse(json['oldSlotStartUtc'] as String),
      oldSlotEndUtc: DateTime.parse(json['oldSlotEndUtc'] as String),
      respondedAt: (json['respondedAt'] as String?) != null
          ? DateTime.parse(json['respondedAt'] as String)
          : null,
      rejectionReason: json['rejectionReason'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    requestId,
    appointmentId,
    referenceCode,
    patientId,
    patientName,
    patientPhone,
    status,
    requestedAt,
    newSlotStartUtc,
    newSlotEndUtc,
    oldSlotStartUtc,
    oldSlotEndUtc,
    respondedAt,
    rejectionReason,
  ];
}

class AppointmentItem extends Equatable {
  const AppointmentItem({
    required this.appointmentId,
    required this.referenceCode,
    required this.doctorId,
    required this.facilityId,
    required this.appointmentDate,
    required this.startTime,
    required this.endTime,
    required this.status,
    this.visitType = 'INITIAL',
    this.doctorName,
    this.facilityName,
    this.patientName,
    this.qrTokenHash,
    this.qrPayload,
    this.reasonForVisit,
    this.consultationSummary,
    this.followUpRecommendation,
    this.patientPhone,
    this.patientGender,
    this.patientAge,
    this.departmentName,
    this.depositRequired = false,
    this.depositAmountEtb,
    this.depositPaid = false,
  });

  final String appointmentId;
  final String referenceCode;
  final String doctorId;
  final String facilityId;
  final String appointmentDate;
  final String startTime;
  final String endTime;
  final String status;
  final String visitType;
  final String? doctorName;
  final String? facilityName;
  final String? patientName;
  final String? qrTokenHash;
  final Map<String, dynamic>? qrPayload;
  final String? reasonForVisit;
  final String? consultationSummary;
  final String? followUpRecommendation;
  final String? patientPhone;
  final String? patientGender;
  final int? patientAge;
  final String? departmentName;
  final bool depositRequired;
  final double? depositAmountEtb;
  final bool depositPaid;

  bool get needsDeposit =>
      status == 'Pending' &&
      depositRequired &&
      (depositAmountEtb ?? 0) > 0 &&
      !depositPaid;

  factory AppointmentItem.fromJson(Map<String, dynamic> json) {
    return AppointmentItem(
      appointmentId: json['appointmentId'] as String,
      referenceCode: json['referenceCode'] as String,
      doctorId: json['doctorId'] as String,
      facilityId: json['facilityId'] as String,
      appointmentDate: json['appointmentDate'] as String,
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      status: json['status'] as String,
      visitType: (json['visitType'] as String?) ?? 'INITIAL',
      doctorName: json['doctorName'] as String?,
      facilityName: json['facilityName'] as String?,
      patientName: json['patientName'] as String?,
      qrTokenHash: json['qrTokenHash'] as String?,
      qrPayload: json['qrPayload'] as Map<String, dynamic>?,
      reasonForVisit: json['reasonForVisit'] as String?,
      consultationSummary: json['consultationSummary'] as String?,
      followUpRecommendation: json['followUpRecommendation'] as String?,
      patientPhone: json['patientPhone'] as String?,
      patientGender: json['patientGender'] as String?,
      patientAge: (json['patientAge'] as num?)?.toInt(),
      departmentName: json['departmentName'] as String?,
      depositRequired: (json['depositRequired'] as bool?) ?? false,
      depositAmountEtb: (json['depositAmountEtb'] as num?)?.toDouble(),
      depositPaid: (json['depositPaid'] as bool?) ?? false,
    );
  }

  @override
  List<Object?> get props => [
    appointmentId,
    referenceCode,
    doctorId,
    facilityId,
    appointmentDate,
    startTime,
    endTime,
    status,
    visitType,
    doctorName,
    facilityName,
    patientName,
    qrTokenHash,
    qrPayload,
    reasonForVisit,
    consultationSummary,
    followUpRecommendation,
    patientPhone,
    patientGender,
    patientAge,
    departmentName,
    depositRequired,
    depositAmountEtb,
    depositPaid,
  ];
}

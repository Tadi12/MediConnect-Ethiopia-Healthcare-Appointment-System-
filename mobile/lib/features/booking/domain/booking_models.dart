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
    this.reason,
    this.requestedBy,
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
  final String? reason;
  final String? requestedBy;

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
      reason: json['reason'] as String?,
      requestedBy: json['requestedBy'] as String?,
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
    reason,
    requestedBy,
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
    this.consultationMode = 'IN_PERSON',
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
    this.dependentId,
    this.dependentName,
    this.dependentRelationship,
    this.checkedInAt,
    this.approvedBy,
    this.approvedAt,
    this.rejectedBy,
    this.rejectedAt,
    this.cancelledBy,
    this.cancelledAt,
    this.cancellationReason,
    this.consultationStartedAt,
    this.consultationCompletedAt,
    this.rescheduleRequestCount,
    this.approvalPolicy,
    this.rejectionReason,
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
  final String consultationMode;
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
  final String? dependentId;
  final String? dependentName;
  final String? dependentRelationship;
  final String? checkedInAt;
  final String? approvedBy;
  final String? approvedAt;
  final String? rejectedBy;
  final String? rejectedAt;
  final String? cancelledBy;
  final String? cancelledAt;
  final String? cancellationReason;
  final String? consultationStartedAt;
  final String? consultationCompletedAt;
  final int? rescheduleRequestCount;
  final String? approvalPolicy;
  final String? rejectionReason;

  bool get isReceptionReview => (approvalPolicy ?? 'MANUAL') == 'MANUAL';

  bool get isVideo => consultationMode == 'VIDEO';

  // 'Approved' still waits for the deposit payment, so it cannot join.
  bool get canJoinVideoCall =>
      isVideo &&
      (status == 'Confirmed' ||
          status == 'Checked-In' ||
          status == 'In-Consultation');

  bool get needsDeposit =>
      ((status == 'Pending' && (approvalPolicy ?? 'MANUAL') == 'AUTO_CONFIRM') ||
              status == 'Approved') &&
      depositRequired &&
      (depositAmountEtb ?? 0) > 0 &&
      !depositPaid;

  bool get canShowQrTicket =>
      status == 'Confirmed' || (status == 'Approved' && !needsDeposit);

  bool get canModify =>
      status == 'Pending' || status == 'Approved' || status == 'Confirmed';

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
      consultationMode:
          (json['consultationMode'] as String?) ?? 'IN_PERSON',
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
      dependentId: json['dependentId'] as String?,
      dependentName: json['dependentName'] as String?,
      dependentRelationship: json['dependentRelationship'] as String?,
      checkedInAt: json['checkedInAt'] as String?,
      approvedBy: json['approvedBy'] as String?,
      approvedAt: json['approvedAt'] as String?,
      rejectedBy: json['rejectedBy'] as String?,
      rejectedAt: json['rejectedAt'] as String?,
      cancelledBy: json['cancelledBy'] as String?,
      cancelledAt: json['cancelledAt'] as String?,
      cancellationReason: json['cancellationReason'] as String?,
      consultationStartedAt: json['consultationStartedAt'] as String?,
      consultationCompletedAt: json['consultationCompletedAt'] as String?,
      rescheduleRequestCount: (json['rescheduleRequestCount'] as num?)?.toInt(),
      approvalPolicy: json['approvalPolicy'] as String?,
      rejectionReason: json['rejectionReason'] as String?,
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
    consultationMode,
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
    dependentId,
    dependentName,
    dependentRelationship,
    checkedInAt,
    approvedBy,
    approvedAt,
    rejectedBy,
    rejectedAt,
    cancelledBy,
    cancelledAt,
    cancellationReason,
    consultationStartedAt,
    consultationCompletedAt,
    rescheduleRequestCount,
    approvalPolicy,
    rejectionReason,
  ];
}

class VideoTokenItem extends Equatable {
  const VideoTokenItem({
    required this.appId,
    required this.channelName,
    required this.token,
    required this.uid,
    required this.expiresInSeconds,
  });

  final String appId;
  final String channelName;
  final String token;
  final int uid;
  final int expiresInSeconds;

  factory VideoTokenItem.fromJson(Map<String, dynamic> json) {
    return VideoTokenItem(
      appId: json['appId'] as String,
      channelName: json['channelName'] as String,
      token: json['token'] as String,
      uid: (json['uid'] as num).toInt(),
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 3600,
    );
  }

  @override
  List<Object?> get props => [appId, channelName, token, uid, expiresInSeconds];
}

class DependentItem extends Equatable {
  const DependentItem({
    required this.dependentId,
    required this.fullName,
    required this.dateOfBirth,
    required this.relationship,
    this.gender,
  });

  final String dependentId;
  final String fullName;
  final String dateOfBirth;
  final String relationship;
  final String? gender;

  String get relationshipLabel => switch (relationship) {
    'CHILD' => 'Child',
    'PARENT' => 'Parent',
    'SPOUSE' => 'Spouse',
    _ => 'Family member',
  };

  factory DependentItem.fromJson(Map<String, dynamic> json) {
    return DependentItem(
      dependentId: json['dependentId'] as String,
      fullName: json['fullName'] as String,
      dateOfBirth: json['dateOfBirth'] as String,
      relationship: json['relationship'] as String,
      gender: json['gender'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    dependentId,
    fullName,
    dateOfBirth,
    relationship,
    gender,
  ];
}

class QueueStatusItem extends Equatable {
  const QueueStatusItem({
    required this.appointmentId,
    required this.status,
    required this.checkedInAhead,
    required this.avgConsultationMinutes,
    required this.estimatedWaitMinutes,
    this.queuePosition,
    this.checkedInAt,
  });

  final String appointmentId;
  final String status;
  final int? queuePosition;
  final int checkedInAhead;
  final int avgConsultationMinutes;
  final int estimatedWaitMinutes;
  final DateTime? checkedInAt;

  factory QueueStatusItem.fromJson(Map<String, dynamic> json) {
    final checkedInRaw = json['checkedInAt'];
    return QueueStatusItem(
      appointmentId: json['appointmentId'] as String,
      status: json['status'] as String,
      queuePosition: (json['queuePosition'] as num?)?.toInt(),
      checkedInAhead: (json['checkedInAhead'] as num?)?.toInt() ?? 0,
      avgConsultationMinutes:
          (json['avgConsultationMinutes'] as num?)?.toInt() ?? 20,
      estimatedWaitMinutes:
          (json['estimatedWaitMinutes'] as num?)?.toInt() ?? 0,
      checkedInAt: checkedInRaw is String && checkedInRaw.isNotEmpty
          ? DateTime.tryParse(checkedInRaw)
          : null,
    );
  }

  @override
  List<Object?> get props => [
    appointmentId,
    status,
    queuePosition,
    checkedInAhead,
    avgConsultationMinutes,
    estimatedWaitMinutes,
    checkedInAt,
  ];
}

class WaitlistEntryItem extends Equatable {
  const WaitlistEntryItem({
    required this.waitlistId,
    required this.doctorId,
    required this.facilityId,
    required this.patientId,
    required this.status,
    this.visitType = 'INITIAL',
    this.reasonForVisit,
    this.slotId,
    this.appointmentId,
    this.doctorName,
    this.facilityName,
    this.slotStartUtc,
    this.slotEndUtc,
    this.offeredAt,
    this.offerExpiresAt,
    this.createdAt,
  });

  final String waitlistId;
  final String doctorId;
  final String facilityId;
  final String patientId;
  final String status;
  final String visitType;
  final String? reasonForVisit;
  final String? slotId;
  final String? appointmentId;
  final String? doctorName;
  final String? facilityName;
  final DateTime? slotStartUtc;
  final DateTime? slotEndUtc;
  final DateTime? offeredAt;
  final DateTime? offerExpiresAt;
  final DateTime? createdAt;

  bool get isOffered => status == 'Offered';
  bool get isWaiting => status == 'Waiting';

  factory WaitlistEntryItem.fromJson(Map<String, dynamic> json) {
    DateTime? parseDt(dynamic value) =>
        value is String && value.isNotEmpty ? DateTime.tryParse(value) : null;

    return WaitlistEntryItem(
      waitlistId: json['waitlistId'] as String,
      doctorId: json['doctorId'] as String,
      facilityId: json['facilityId'] as String,
      patientId: (json['patientId'] as String?) ?? '',
      status: json['status'] as String,
      visitType: (json['visitType'] as String?) ?? 'INITIAL',
      reasonForVisit: json['reasonForVisit'] as String?,
      slotId: json['slotId'] as String?,
      appointmentId: json['appointmentId'] as String?,
      doctorName: json['doctorName'] as String?,
      facilityName: json['facilityName'] as String?,
      slotStartUtc: parseDt(json['slotStartUtc']),
      slotEndUtc: parseDt(json['slotEndUtc']),
      offeredAt: parseDt(json['offeredAt']),
      offerExpiresAt: parseDt(json['offerExpiresAt']),
      createdAt: parseDt(json['createdAt']),
    );
  }

  @override
  List<Object?> get props => [
    waitlistId,
    doctorId,
    facilityId,
    patientId,
    status,
    visitType,
    reasonForVisit,
    slotId,
    appointmentId,
    doctorName,
    facilityName,
    slotStartUtc,
    slotEndUtc,
    offeredAt,
    offerExpiresAt,
    createdAt,
  ];
}

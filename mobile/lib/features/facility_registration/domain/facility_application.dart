import '../../../core/l10n/app_strings.dart';

enum FacilityApplicationStatus {
  draft,
  submitted,
  underReview,
  additionalInfoRequired,
  approved,
  rejected,
}

FacilityApplicationStatus facilityApplicationStatusFromJson(String? value) {
  switch (value) {
    case 'SUBMITTED':
      return FacilityApplicationStatus.submitted;
    case 'UNDER_REVIEW':
      return FacilityApplicationStatus.underReview;
    case 'ADDITIONAL_INFO_REQUIRED':
      return FacilityApplicationStatus.additionalInfoRequired;
    case 'APPROVED':
      return FacilityApplicationStatus.approved;
    case 'REJECTED':
      return FacilityApplicationStatus.rejected;
    case 'DRAFT':
    default:
      return FacilityApplicationStatus.draft;
  }
}

String facilityApplicationStatusToJson(FacilityApplicationStatus status) {
  switch (status) {
    case FacilityApplicationStatus.submitted:
      return 'SUBMITTED';
    case FacilityApplicationStatus.underReview:
      return 'UNDER_REVIEW';
    case FacilityApplicationStatus.additionalInfoRequired:
      return 'ADDITIONAL_INFO_REQUIRED';
    case FacilityApplicationStatus.approved:
      return 'APPROVED';
    case FacilityApplicationStatus.rejected:
      return 'REJECTED';
    case FacilityApplicationStatus.draft:
      return 'DRAFT';
  }
}

AppStrings _toAppStrings(Object langOrBool) {
  if (langOrBool is AppStrings) return langOrBool;
  if (langOrBool is AppLanguage) return AppStrings(langOrBool);
  if (langOrBool is bool) {
    return AppStrings(langOrBool ? AppLanguage.am : AppLanguage.en);
  }
  return AppStrings(AppLanguage.en);
}

String facilityApplicationStatusLabel(
  FacilityApplicationStatus status,
  Object langOrBool,
) {
  final s = _toAppStrings(langOrBool);
  switch (status) {
    case FacilityApplicationStatus.draft:
      return s.pick(en: 'Draft', am: 'ረቂቅ', om: 'Wixinee', ti: 'ረቂቕ');
    case FacilityApplicationStatus.submitted:
      return s.pick(en: 'Submitted', am: 'ገብቷል', om: 'Galmeeffameera', ti: 'ተላኢኹ');
    case FacilityApplicationStatus.underReview:
      return s.pick(
        en: 'Under review',
        am: 'በግምገማ ላይ',
        om: 'Gamaaggama irra jira',
        ti: 'ኣብ ግምገማ',
      );
    case FacilityApplicationStatus.additionalInfoRequired:
      return s.pick(
        en: 'Additional information required',
        am: 'ተጨማሪ መረጃ ያስፈልጋል',
        om: 'Odeeffannoon dabalataa barbaachisa',
        ti: 'ተወሳኺ ሓበሬታ የድሊ',
      );
    case FacilityApplicationStatus.approved:
      return s.pick(
        en: 'Approved',
        am: 'ጸድቋል',
        om: 'Mirkanaa\'eera',
        ti: 'ጸዲቑ',
      );
    case FacilityApplicationStatus.rejected:
      return s.pick(
        en: 'Rejected',
        am: 'ውድቅ ተደርጓል',
        om: 'Kufameera',
        ti: 'ተነጺጉ',
      );
  }
}

enum FacilityDocumentType {
  operatingLicense,
  registrationCertificate,
  authorizationLetter,
  other,
}

FacilityDocumentType facilityDocumentTypeFromJson(String? value) {
  switch (value) {
    case 'REGISTRATION_CERTIFICATE':
      return FacilityDocumentType.registrationCertificate;
    case 'AUTHORIZATION_LETTER':
      return FacilityDocumentType.authorizationLetter;
    case 'OTHER':
      return FacilityDocumentType.other;
    case 'OPERATING_LICENSE':
    default:
      return FacilityDocumentType.operatingLicense;
  }
}

String facilityDocumentTypeToJson(FacilityDocumentType type) {
  switch (type) {
    case FacilityDocumentType.registrationCertificate:
      return 'REGISTRATION_CERTIFICATE';
    case FacilityDocumentType.authorizationLetter:
      return 'AUTHORIZATION_LETTER';
    case FacilityDocumentType.other:
      return 'OTHER';
    case FacilityDocumentType.operatingLicense:
      return 'OPERATING_LICENSE';
  }
}

String facilityDocumentTypeLabel(FacilityDocumentType type, Object langOrBool) {
  final s = _toAppStrings(langOrBool);
  switch (type) {
    case FacilityDocumentType.operatingLicense:
      return s.pick(
        en: 'Operating license',
        am: 'የአሠራር ፈቃድ',
        om: 'Hayyama hojii',
        ti: 'ፍቓድ ስራሕ',
      );
    case FacilityDocumentType.registrationCertificate:
      return s.pick(
        en: 'Registration certificate',
        am: 'የምዝገባ ሰርተፊኬት',
        om: 'Waraqaa ragaa galmee',
        ti: 'ምስክር ወረቐት ምዝገባ',
      );
    case FacilityDocumentType.authorizationLetter:
      return s.pick(
        en: 'Authorization letter',
        am: 'የሥልጣን ደብዳቤ',
        om: 'Xalayaa aangoo',
        ti: 'ደብዳቤ ስልጣን',
      );
    case FacilityDocumentType.other:
      return s.pick(
        en: 'Other document',
        am: 'ሌላ ሰነድ',
        om: 'Sanada biraa',
        ti: 'ካልእ ሰነድ',
      );
  }
}

enum DocumentVerificationStatus {
  pending,
  verified,
  invalid,
  expired,
  infoRequired,
}

DocumentVerificationStatus documentVerificationStatusFromJson(String? value) {
  switch (value) {
    case 'VERIFIED':
      return DocumentVerificationStatus.verified;
    case 'INVALID':
      return DocumentVerificationStatus.invalid;
    case 'EXPIRED':
      return DocumentVerificationStatus.expired;
    case 'INFO_REQUIRED':
      return DocumentVerificationStatus.infoRequired;
    case 'PENDING':
    default:
      return DocumentVerificationStatus.pending;
  }
}

String documentVerificationStatusToJson(DocumentVerificationStatus status) {
  switch (status) {
    case DocumentVerificationStatus.verified:
      return 'VERIFIED';
    case DocumentVerificationStatus.invalid:
      return 'INVALID';
    case DocumentVerificationStatus.expired:
      return 'EXPIRED';
    case DocumentVerificationStatus.infoRequired:
      return 'INFO_REQUIRED';
    case DocumentVerificationStatus.pending:
      return 'PENDING';
  }
}

String documentVerificationStatusLabel(
  DocumentVerificationStatus status,
  Object langOrBool,
) {
  final s = _toAppStrings(langOrBool);
  switch (status) {
    case DocumentVerificationStatus.pending:
      return s.pick(
        en: 'Pending verification',
        am: 'በግምገማ በመጠባበቅ ላይ',
        om: 'Mirkaneessa eegaa jira',
        ti: 'ምርግጋጽ ይጽበ ኣሎ',
      );
    case DocumentVerificationStatus.verified:
      return s.pick(
        en: 'Verified',
        am: 'ተረጋግጧል',
        om: 'Mirkanaa\'eera',
        ti: 'ተረጋጊጹ',
      );
    case DocumentVerificationStatus.invalid:
      return s.pick(
        en: 'Invalid',
        am: 'ልክ ያልሆነ',
        om: 'Sirrii miti',
        ti: 'ዘይቅኑዕ',
      );
    case DocumentVerificationStatus.expired:
      return s.pick(
        en: 'Expired',
        am: 'ጊዜው አልፏል',
        om: 'Yeroon isaa darbeera',
        ti: 'ግዜኡ ሓሊፉ',
      );
    case DocumentVerificationStatus.infoRequired:
      return s.pick(
        en: 'Information required',
        am: 'መረጃ ያስፈልጋል',
        om: 'Odeeffannoon barbaachisa',
        ti: 'ሓበሬታ የድሊ',
      );
  }
}

class FacilityApplication {
  const FacilityApplication({
    required this.applicationId,
    required this.applicationReference,
    required this.applicantUserId,
    this.facilityId,
    required this.facilityName,
    this.facilityNameAmharic,
    this.facilityType = 'Hospital',
    this.description,
    this.registrationNumber,
    this.licenseNumber,
    this.licenseIssuingAuthority,
    this.yearEstablished,
    this.officialEmail,
    this.officialPhone,
    this.alternatePhone,
    this.website,
    this.region = 'Addis Ababa',
    this.zone,
    this.city = 'Addis Ababa',
    this.subCity,
    this.streetAddress,
    this.latitude,
    this.longitude,
    this.services,
    this.specialties,
    this.departments,
    this.operatingHours,
    this.emergencyServices = false,
    this.appointmentAvailability = true,
    this.representativeFullName,
    this.representativeTitle,
    this.representativePhone,
    this.representativeEmail,
    this.representativeAuthorizationConfirmed = false,
    this.submissionConfirmed = false,
    this.status = FacilityApplicationStatus.draft,
    this.submittedAt,
    this.rejectionReason,
    this.infoRequestMessage,
    this.requiredDocumentCount,
    this.verifiedDocumentCount,
    this.pendingDocumentCount,
    this.createdAt,
    this.updatedAt,
  });

  final String applicationId;
  final String applicationReference;
  final String applicantUserId;
  final String? facilityId;
  final String facilityName;
  final String? facilityNameAmharic;
  final String facilityType;
  final String? description;
  final String? registrationNumber;
  final String? licenseNumber;
  final String? licenseIssuingAuthority;
  final int? yearEstablished;
  final String? officialEmail;
  final String? officialPhone;
  final String? alternatePhone;
  final String? website;
  final String region;
  final String? zone;
  final String city;
  final String? subCity;
  final String? streetAddress;
  final double? latitude;
  final double? longitude;
  final String? services;
  final String? specialties;
  final String? departments;
  final String? operatingHours;
  final bool emergencyServices;
  final bool appointmentAvailability;
  final String? representativeFullName;
  final String? representativeTitle;
  final String? representativePhone;
  final String? representativeEmail;
  final bool representativeAuthorizationConfirmed;
  final bool submissionConfirmed;
  final FacilityApplicationStatus status;
  final DateTime? submittedAt;
  final String? rejectionReason;
  final String? infoRequestMessage;
  final int? requiredDocumentCount;
  final int? verifiedDocumentCount;
  final int? pendingDocumentCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isEditable =>
      status == FacilityApplicationStatus.draft ||
      status == FacilityApplicationStatus.additionalInfoRequired;

  static String? _str(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v == null) return null;
    final s = v.toString();
    return s.isEmpty ? null : s;
  }

  static DateTime? _date(Map<String, dynamic> json, String key) {
    final v = _str(json, key);
    return v == null ? null : DateTime.tryParse(v);
  }

  factory FacilityApplication.fromJson(Map<String, dynamic> json) {
    return FacilityApplication(
      applicationId: _str(json, 'applicationId') ?? '',
      applicationReference: _str(json, 'applicationReference') ?? '',
      applicantUserId: _str(json, 'applicantUserId') ?? '',
      facilityId: _str(json, 'facilityId'),
      facilityName: _str(json, 'facilityName') ?? '',
      facilityNameAmharic: _str(json, 'facilityNameAmharic'),
      facilityType: _str(json, 'facilityType') ?? 'Hospital',
      description: _str(json, 'description'),
      registrationNumber: _str(json, 'registrationNumber'),
      licenseNumber: _str(json, 'licenseNumber'),
      licenseIssuingAuthority: _str(json, 'licenseIssuingAuthority'),
      yearEstablished: json['yearEstablished'] == null
          ? null
          : (json['yearEstablished'] as num).toInt(),
      officialEmail: _str(json, 'officialEmail'),
      officialPhone: _str(json, 'officialPhone'),
      alternatePhone: _str(json, 'alternatePhone'),
      website: _str(json, 'website'),
      region: _str(json, 'region') ?? 'Addis Ababa',
      zone: _str(json, 'zone'),
      city: _str(json, 'city') ?? 'Addis Ababa',
      subCity: _str(json, 'subCity'),
      streetAddress: _str(json, 'streetAddress'),
      latitude: json['latitude'] == null
          ? null
          : (json['latitude'] as num).toDouble(),
      longitude: json['longitude'] == null
          ? null
          : (json['longitude'] as num).toDouble(),
      services: _str(json, 'services'),
      specialties: _str(json, 'specialties'),
      departments: _str(json, 'departments'),
      operatingHours: _str(json, 'operatingHours'),
      emergencyServices: json['emergencyServices'] == true,
      appointmentAvailability: json['appointmentAvailability'] != false,
      representativeFullName: _str(json, 'representativeFullName'),
      representativeTitle: _str(json, 'representativeTitle'),
      representativePhone: _str(json, 'representativePhone'),
      representativeEmail: _str(json, 'representativeEmail'),
      representativeAuthorizationConfirmed:
          json['representativeAuthorizationConfirmed'] == true,
      submissionConfirmed: json['submissionConfirmed'] == true,
      status: facilityApplicationStatusFromJson(_str(json, 'status')),
      submittedAt: _date(json, 'submittedAt'),
      rejectionReason: _str(json, 'rejectionReason'),
      infoRequestMessage: _str(json, 'infoRequestMessage'),
      requiredDocumentCount: json['requiredDocumentCount'] == null
          ? null
          : (json['requiredDocumentCount'] as num).toInt(),
      verifiedDocumentCount: json['verifiedDocumentCount'] == null
          ? null
          : (json['verifiedDocumentCount'] as num).toInt(),
      pendingDocumentCount: json['pendingDocumentCount'] == null
          ? null
          : (json['pendingDocumentCount'] as num).toInt(),
      createdAt: _date(json, 'createdAt'),
      updatedAt: _date(json, 'updatedAt'),
    );
  }

  FacilityApplication copyWith({
    FacilityApplicationStatus? status,
    String? facilityId,
  }) {
    return FacilityApplication(
      applicationId: applicationId,
      applicationReference: applicationReference,
      applicantUserId: applicantUserId,
      facilityId: facilityId ?? this.facilityId,
      facilityName: facilityName,
      facilityNameAmharic: facilityNameAmharic,
      facilityType: facilityType,
      description: description,
      registrationNumber: registrationNumber,
      licenseNumber: licenseNumber,
      licenseIssuingAuthority: licenseIssuingAuthority,
      yearEstablished: yearEstablished,
      officialEmail: officialEmail,
      officialPhone: officialPhone,
      alternatePhone: alternatePhone,
      website: website,
      region: region,
      zone: zone,
      city: city,
      subCity: subCity,
      streetAddress: streetAddress,
      latitude: latitude,
      longitude: longitude,
      services: services,
      specialties: specialties,
      departments: departments,
      operatingHours: operatingHours,
      emergencyServices: emergencyServices,
      appointmentAvailability: appointmentAvailability,
      representativeFullName: representativeFullName,
      representativeTitle: representativeTitle,
      representativePhone: representativePhone,
      representativeEmail: representativeEmail,
      representativeAuthorizationConfirmed:
          representativeAuthorizationConfirmed,
      submissionConfirmed: submissionConfirmed,
      status: status ?? this.status,
      submittedAt: submittedAt,
      rejectionReason: rejectionReason,
      infoRequestMessage: infoRequestMessage,
      requiredDocumentCount: requiredDocumentCount,
      verifiedDocumentCount: verifiedDocumentCount,
      pendingDocumentCount: pendingDocumentCount,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}

class FacilityApplicationDocument {
  const FacilityApplicationDocument({
    required this.documentId,
    required this.applicationId,
    required this.documentType,
    required this.fileName,
    required this.mimeType,
    required this.fileSize,
    this.isRequired = false,
    this.isCurrent = true,
    this.verificationStatus = DocumentVerificationStatus.pending,
    this.verificationNotes,
    this.verifiedAt,
    this.createdAt,
  });

  final String documentId;
  final String applicationId;
  final FacilityDocumentType documentType;
  final String fileName;
  final String mimeType;
  final int fileSize;
  final bool isRequired;
  final bool isCurrent;
  final DocumentVerificationStatus verificationStatus;
  final String? verificationNotes;
  final DateTime? verifiedAt;
  final DateTime? createdAt;

  factory FacilityApplicationDocument.fromJson(Map<String, dynamic> json) {
    return FacilityApplicationDocument(
      documentId: FacilityApplication._str(json, 'documentId') ?? '',
      applicationId: FacilityApplication._str(json, 'applicationId') ?? '',
      documentType: facilityDocumentTypeFromJson(
        FacilityApplication._str(json, 'documentType'),
      ),
      fileName: FacilityApplication._str(json, 'fileName') ?? 'document',
      mimeType: FacilityApplication._str(json, 'mimeType') ?? '',
      fileSize: json['fileSize'] == null
          ? 0
          : (json['fileSize'] as num).toInt(),
      isRequired: json['isRequired'] == true,
      isCurrent: json['isCurrent'] != false,
      verificationStatus: documentVerificationStatusFromJson(
        FacilityApplication._str(json, 'verificationStatus'),
      ),
      verificationNotes: FacilityApplication._str(json, 'verificationNotes'),
      verifiedAt: FacilityApplication._date(json, 'verifiedAt'),
      createdAt: FacilityApplication._date(json, 'createdAt'),
    );
  }
}

class FacilityApplicationStats {
  const FacilityApplicationStats({
    this.total = 0,
    this.newCount = 0,
    this.submitted = 0,
    this.underReview = 0,
    this.infoRequired = 0,
    this.approved = 0,
    this.rejected = 0,
    this.pendingDocuments = 0,
  });

  final int total;
  final int newCount;
  final int submitted;
  final int underReview;
  final int infoRequired;
  final int approved;
  final int rejected;
  final int pendingDocuments;

  factory FacilityApplicationStats.fromJson(Map<String, dynamic> json) {
    int n(String key) => json[key] == null ? 0 : (json[key] as num).toInt();
    return FacilityApplicationStats(
      total: n('total'),
      newCount: n('newCount'),
      submitted: n('submitted'),
      underReview: n('underReview'),
      infoRequired: n('infoRequired'),
      approved: n('approved'),
      rejected: n('rejected'),
      pendingDocuments: n('pendingDocuments'),
    );
  }
}

class FacilityInvitation {
  const FacilityInvitation({
    required this.invitationId,
    required this.facilityId,
    this.applicationId,
    required this.invitedEmail,
    required this.status,
    this.expiresAt,
    this.acceptedAt,
    this.revokedAt,
    this.createdAt,
  });

  final String invitationId;
  final String facilityId;
  final String? applicationId;
  final String invitedEmail;
  final String status;
  final DateTime? expiresAt;
  final DateTime? acceptedAt;
  final DateTime? revokedAt;
  final DateTime? createdAt;

  factory FacilityInvitation.fromJson(Map<String, dynamic> json) {
    return FacilityInvitation(
      invitationId: FacilityApplication._str(json, 'invitationId') ?? '',
      facilityId: FacilityApplication._str(json, 'facilityId') ?? '',
      applicationId: FacilityApplication._str(json, 'applicationId'),
      invitedEmail: FacilityApplication._str(json, 'invitedEmail') ?? '',
      status: FacilityApplication._str(json, 'status') ?? 'PENDING',
      expiresAt: FacilityApplication._date(json, 'expiresAt'),
      acceptedAt: FacilityApplication._date(json, 'acceptedAt'),
      revokedAt: FacilityApplication._date(json, 'revokedAt'),
      createdAt: FacilityApplication._date(json, 'createdAt'),
    );
  }
}

class FacilityApplicationAuditEntry {
  const FacilityApplicationAuditEntry({
    required this.auditId,
    this.actorUserId,
    this.actorRole,
    required this.action,
    this.description,
    this.previousStatus,
    this.newStatus,
    this.createdAt,
  });

  final String auditId;
  final String? actorUserId;
  final String? actorRole;
  final String action;
  final String? description;
  final String? previousStatus;
  final String? newStatus;
  final DateTime? createdAt;

  factory FacilityApplicationAuditEntry.fromJson(Map<String, dynamic> json) {
    return FacilityApplicationAuditEntry(
      auditId: FacilityApplication._str(json, 'auditId') ?? '',
      actorUserId: FacilityApplication._str(json, 'actorUserId'),
      actorRole: FacilityApplication._str(json, 'actorRole'),
      action: FacilityApplication._str(json, 'action') ?? '',
      description: FacilityApplication._str(json, 'description'),
      previousStatus: FacilityApplication._str(json, 'previousStatus'),
      newStatus: FacilityApplication._str(json, 'newStatus'),
      createdAt: FacilityApplication._date(json, 'createdAt'),
    );
  }
}

class FacilityApplicationListResult {
  const FacilityApplicationListResult({
    required this.items,
    required this.total,
  });

  final List<FacilityApplication> items;
  final int total;
}

class FacilityApplicationApprovalResult {
  const FacilityApplicationApprovalResult({
    required this.facilityId,
    required this.invitationId,
    required this.invitedEmail,
    required this.invitationToken,
    this.invitationExpiresAt,
  });

  final String facilityId;
  final String invitationId;
  final String invitedEmail;
  final String invitationToken;
  final DateTime? invitationExpiresAt;
}

class FacilityInvitationAcceptResult {
  const FacilityInvitationAcceptResult({
    required this.userId,
    required this.facilityId,
    this.accessToken,
    this.refreshToken,
  });

  final String userId;
  final String facilityId;
  final String? accessToken;
  final String? refreshToken;
}

class FacilityInvitationPreview {
  const FacilityInvitationPreview({
    required this.invitationId,
    required this.facilityId,
    required this.invitedEmail,
    this.expiresAt,
  });

  final String invitationId;
  final String facilityId;
  final String invitedEmail;
  final DateTime? expiresAt;
}

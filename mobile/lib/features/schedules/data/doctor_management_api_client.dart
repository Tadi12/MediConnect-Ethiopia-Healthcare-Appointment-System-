import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class SpecializationItem {
  const SpecializationItem({
    required this.specializationId,
    required this.nameEn,
    required this.nameAm,
  });

  final String specializationId;
  final String nameEn;
  final String nameAm;

  factory SpecializationItem.fromJson(Map<String, dynamic> json) {
    return SpecializationItem(
      specializationId: json['specializationId'] as String,
      nameEn: json['nameEn'] as String,
      nameAm: (json['nameAm'] as String?) ?? '',
    );
  }
}

class DoctorScheduleBlock {
  const DoctorScheduleBlock({
    required this.scheduleId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.slotDurationMin,
  });

  final String scheduleId;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final int slotDurationMin;

  factory DoctorScheduleBlock.fromJson(Map<String, dynamic> json) {
    return DoctorScheduleBlock(
      scheduleId: json['scheduleId'] as String,
      dayOfWeek: (json['dayOfWeek'] as num).toInt(),
      startTime: json['startTime'] as String,
      endTime: json['endTime'] as String,
      slotDurationMin: (json['slotDurationMin'] as num).toInt(),
    );
  }
}

class DoctorProfileDetail {
  const DoctorProfileDetail({
    required this.doctorId,
    required this.facilityId,
    required this.fullName,
    required this.licenseNumber,
    required this.consultationFeeEtb,
    required this.spokenLanguages,
    required this.isActive,
    this.qualification,
    this.bio,
    this.profilePictureUrl,
    this.schedules = const [],
    this.yearsExperience = 0,
    this.specializationId,
    this.notificationPreferences = const DoctorNotificationPreferences(),
  });

  final String doctorId;
  final String facilityId;
  final String fullName;
  final String? qualification;
  final String licenseNumber;
  final double consultationFeeEtb;
  final String? bio;
  final String spokenLanguages;
  final String? profilePictureUrl;
  final bool isActive;
  final List<DoctorScheduleBlock> schedules;
  final int yearsExperience;
  final String? specializationId;
  final DoctorNotificationPreferences notificationPreferences;

  factory DoctorProfileDetail.fromJson(Map<String, dynamic> json) {
    final rawSchedules = (json['schedules'] as List<dynamic>?) ?? const [];
    return DoctorProfileDetail(
      doctorId: json['doctorId'] as String,
      facilityId: json['facilityId'] as String,
      fullName: json['fullName'] as String,
      qualification: json['qualification'] as String?,
      licenseNumber: json['licenseNumber'] as String,
      consultationFeeEtb: ((json['consultationFeeEtb'] as num?) ?? 0)
          .toDouble(),
      bio: json['bio'] as String?,
      spokenLanguages:
          (json['spokenLanguages'] as String?) ?? 'English, Amharic',
      profilePictureUrl: json['profilePictureUrl'] as String?,
      isActive: (json['isActive'] as bool?) ?? true,
      schedules: rawSchedules
          .whereType<Map<String, dynamic>>()
          .map(DoctorScheduleBlock.fromJson)
          .toList(),
      yearsExperience: (json['yearsExperience'] as num?)?.toInt() ?? 0,
      specializationId: json['specializationId'] as String?,
      notificationPreferences: DoctorNotificationPreferences.fromJson(
        (json['notificationPreferences'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class DoctorNotificationPreferences {
  const DoctorNotificationPreferences({
    this.appointmentRequests = true,
    this.patientCheckinAlerts = true,
  });

  final bool appointmentRequests;
  final bool patientCheckinAlerts;

  factory DoctorNotificationPreferences.fromJson(Map<String, dynamic> json) {
    return DoctorNotificationPreferences(
      appointmentRequests: json['appointmentRequests'] as bool? ?? true,
      patientCheckinAlerts: json['patientCheckinAlerts'] as bool? ?? true,
    );
  }
}

class FacilityStaffItem {
  const FacilityStaffItem({
    required this.userId,
    required this.facilityId,
    required this.fullName,
    required this.email,
    required this.phoneE164,
    required this.role,
    required this.isActive,
    this.doctorId,
    this.qualification,
    this.licenseNumber,
  });

  final String userId;
  final String facilityId;
  final String fullName;
  final String email;
  final String phoneE164;
  final String role;
  final bool isActive;
  final String? doctorId;
  final String? qualification;
  final String? licenseNumber;

  factory FacilityStaffItem.fromJson(Map<String, dynamic> json) {
    return FacilityStaffItem(
      userId: json['userId'] as String,
      facilityId: json['facilityId'] as String,
      fullName: (json['fullName'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      phoneE164: (json['phoneE164'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'DOCTOR',
      isActive: (json['isActive'] as bool?) ?? true,
      doctorId: json['doctorId'] as String?,
      qualification: json['qualification'] as String?,
      licenseNumber: json['licenseNumber'] as String?,
    );
  }
}

abstract class DoctorManagementGateway {
  Future<DoctorProfileDetail> getMyProfile({required String accessToken});

  Future<DoctorProfileDetail> getDoctorProfile({required String doctorId});

  Future<DoctorProfileDetail> updateMyProfile({
    required String accessToken,
    String? fullName,
    String? qualification,
    String? bio,
    double? consultationFeeEtb,
    String? spokenLanguages,
    String? profilePictureUrl,
    int? yearsExperience,
    DoctorNotificationPreferences? notificationPreferences,
  });

  Future<DoctorProfileDetail> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  });

  Future<List<SpecializationItem>> listSpecializations();

  Future<List<DoctorProfileDetail>> listFacilityDoctors({
    required String facilityId,
  });

  Future<DoctorProfileDetail> createDoctorAccount({
    required String accessToken,
    required String facilityId,
    required String specializationId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String licenseNumber,
    String? qualification,
    double consultationFeeEtb = 0,
  });

  Future<void> setDoctorActive({
    required String accessToken,
    required String doctorId,
    required bool isActive,
  });

  Future<List<FacilityStaffItem>> listFacilityStaff({
    required String accessToken,
    String? query,
  });

  Future<FacilityStaffItem> createReceptionistAccount({
    required String accessToken,
    required String facilityId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
  });

  Future<void> setStaffActive({
    required String accessToken,
    required String userId,
    required bool isActive,
  });
}

class DoctorManagementApiClient implements DoctorManagementGateway {
  DoctorManagementApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<DoctorProfileDetail> getMyProfile({
    required String accessToken,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/doctors/me'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not load profile.');
    }
    return DoctorProfileDetail.fromJson(data);
  }

  @override
  Future<DoctorProfileDetail> getDoctorProfile({
    required String doctorId,
  }) async {
    final res = await _client.get(Uri.parse('$_baseUrl/doctors/$doctorId'));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not load doctor schedule.',
      );
    }
    return DoctorProfileDetail.fromJson(data);
  }

  @override
  Future<DoctorProfileDetail> updateMyProfile({
    required String accessToken,
    String? fullName,
    String? qualification,
    String? bio,
    double? consultationFeeEtb,
    String? spokenLanguages,
    String? profilePictureUrl,
    int? yearsExperience,
    DoctorNotificationPreferences? notificationPreferences,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/doctors/me'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'fullName': ?fullName,
        'qualification': ?qualification,
        'bio': ?bio,
        'consultationFeeEtb': ?consultationFeeEtb,
        'spokenLanguages': ?spokenLanguages,
        'profilePictureUrl': ?profilePictureUrl,
        'yearsExperience': ?yearsExperience,
        if (notificationPreferences != null)
          'notificationPreferences': {
            'appointmentRequests': notificationPreferences.appointmentRequests,
            'patientCheckinAlerts':
                notificationPreferences.patientCheckinAlerts,
          },
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not update profile.',
      );
    }
    return DoctorProfileDetail.fromJson(data);
  }

  @override
  Future<DoctorProfileDetail> uploadMyAvatar({
    required String accessToken,
    required String mimeType,
    required List<int> bytes,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/doctors/me/avatar'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'mimeType': mimeType,
        'dataBase64': base64Encode(bytes),
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not upload profile picture.',
      );
    }
    return DoctorProfileDetail.fromJson(data);
  }

  @override
  Future<List<SpecializationItem>> listSpecializations() async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/doctors/specializations'),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not load specializations.',
      );
    }
    final items = (data['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(SpecializationItem.fromJson)
        .toList();
  }

  @override
  Future<List<DoctorProfileDetail>> listFacilityDoctors({
    required String facilityId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/doctors?facilityId=$facilityId&limit=50'),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not load doctors.');
    }
    final items = (data['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(DoctorProfileDetail.fromJson)
        .toList();
  }

  @override
  Future<DoctorProfileDetail> createDoctorAccount({
    required String accessToken,
    required String facilityId,
    required String specializationId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String licenseNumber,
    String? qualification,
    double consultationFeeEtb = 0,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/doctors'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'facilityId': facilityId,
        'specializationId': specializationId,
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'licenseNumber': licenseNumber,
        if (qualification != null && qualification.isNotEmpty)
          'qualification': qualification,
        'consultationFeeEtb': consultationFeeEtb,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not create doctor.');
    }
    return DoctorProfileDetail.fromJson(data);
  }

  @override
  Future<void> setDoctorActive({
    required String accessToken,
    required String doctorId,
    required bool isActive,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/doctors/$doctorId/status'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({'isActive': isActive}),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception(
        (data['error'] as String?) ?? 'Could not update doctor status.',
      );
    }
  }

  @override
  Future<List<FacilityStaffItem>> listFacilityStaff({
    required String accessToken,
    String? query,
  }) async {
    final uri = Uri.parse('$_baseUrl/doctors/staff').replace(
      queryParameters: {
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final res = await _client.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception((data['error'] as String?) ?? 'Could not load staff.');
    }
    final items = (data['items'] as List<dynamic>?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(FacilityStaffItem.fromJson)
        .toList();
  }

  @override
  Future<FacilityStaffItem> createReceptionistAccount({
    required String accessToken,
    required String facilityId,
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final res = await _client.post(
      Uri.parse('$_baseUrl/doctors/receptionists'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({
        'facilityId': facilityId,
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
      }),
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not create receptionist.',
      );
    }
    return FacilityStaffItem.fromJson(data);
  }

  @override
  Future<void> setStaffActive({
    required String accessToken,
    required String userId,
    required bool isActive,
  }) async {
    final res = await _client.patch(
      Uri.parse('$_baseUrl/doctors/staff/$userId/status'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $accessToken',
      },
      body: jsonEncode({'isActive': isActive}),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      throw Exception(
        (data['error'] as String?) ?? 'Could not update staff status.',
      );
    }
  }
}

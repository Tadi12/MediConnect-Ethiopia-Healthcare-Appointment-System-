import 'package:equatable/equatable.dart';

import 'auth_models.dart';

/// Unified profile returned by `GET /auth/me/profile` for every non-doctor
/// role. Doctor profiles keep using the existing `/doctors/me` contract.
class UserProfile extends Equatable {
  const UserProfile({
    required this.userId,
    required this.role,
    required this.phoneE164,
    required this.email,
    required this.preferredLang,
    required this.calendarPref,
    this.fullName,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.emergencyContactName,
    this.emergencyContactPhone,
    this.jobTitle,
    this.specializationName,
    this.facilityName,
    this.facilityType,
    this.profilePictureUrl,
  });

  final String userId;
  final UserRole role;
  final String? phoneE164;
  final String email;
  final String preferredLang;
  final String calendarPref;
  final String? fullName;
  final String? gender;
  final String? dateOfBirth;
  final String? address;
  final String? emergencyContactName;
  final String? emergencyContactPhone;
  final String? jobTitle;
  final String? specializationName;
  final String? facilityName;
  final String? facilityType;
  final String? profilePictureUrl;

  String get firstName {
    final name = fullName?.trim() ?? '';
    if (name.isEmpty) return '';
    return name.split(RegExp(r'\s+')).first;
  }

  String get lastName {
    final name = fullName?.trim() ?? '';
    final parts = name.split(RegExp(r'\s+'));
    if (parts.length < 2) return '';
    return parts.sublist(1).join(' ');
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    String? str(String key) => json[key] as String?;
    return UserProfile(
      userId: json['userId'] as String,
      role: UserRole.fromApi(json['role'] as String),
      phoneE164: json['phoneE164'] as String?,
      email: json['email'] as String,
      preferredLang: json['preferredLang'] as String? ?? 'en',
      calendarPref: json['calendarPref'] as String? ?? 'GC',
      fullName: str('fullName'),
      gender: str('gender'),
      dateOfBirth: str('dateOfBirth'),
      address: str('address'),
      emergencyContactName: str('emergencyContactName'),
      emergencyContactPhone: str('emergencyContactPhone'),
      jobTitle: str('jobTitle'),
      specializationName: str('specializationName'),
      facilityName: str('facilityName'),
      facilityType: str('facilityType'),
      profilePictureUrl: str('profilePictureUrl'),
    );
  }

  @override
  List<Object?> get props => [
    userId,
    role,
    phoneE164,
    email,
    preferredLang,
    calendarPref,
    fullName,
    gender,
    dateOfBirth,
    address,
    emergencyContactName,
    emergencyContactPhone,
    jobTitle,
    specializationName,
    facilityName,
    facilityType,
    profilePictureUrl,
  ];
}

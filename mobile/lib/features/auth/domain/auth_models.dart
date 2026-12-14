import 'package:equatable/equatable.dart';

enum UserRole {
  patient,
  doctor,
  facilityAdmin,
  checkInStaff,
  systemAdmin;

  static UserRole fromApi(String raw) {
    switch (raw) {
      case 'DOCTOR':
        return UserRole.doctor;
      case 'FACILITY_ADMIN':
        return UserRole.facilityAdmin;
      case 'CHECK_IN_STAFF':
        return UserRole.checkInStaff;
      case 'SYSTEM_ADMIN':
        return UserRole.systemAdmin;
      default:
        return UserRole.patient;
    }
  }

  String get displayName {
    switch (this) {
      case UserRole.patient:
        return 'Patient';
      case UserRole.doctor:
        return 'Doctor';
      case UserRole.facilityAdmin:
        return 'Facility Admin';
      case UserRole.checkInStaff:
        return 'Check-In Staff';
      case UserRole.systemAdmin:
        return 'System Admin';
    }
  }
}

class AuthUser extends Equatable {
  const AuthUser({
    required this.userId,
    required this.phoneE164,
    required this.email,
    required this.role,
  });

  final String userId;
  final String? phoneE164;
  final String email;
  final UserRole role;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      userId: json['userId'] as String,
      phoneE164: json['phoneE164'] as String?,
      email: json['email'] as String,
      role: UserRole.fromApi(json['role'] as String),
    );
  }

  @override
  List<Object?> get props => [userId, phoneE164, email, role];
}

class AuthSession extends Equatable {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  final String accessToken;
  final String refreshToken;
  final AuthUser user;

  @override
  List<Object?> get props => [accessToken, refreshToken, user];
}

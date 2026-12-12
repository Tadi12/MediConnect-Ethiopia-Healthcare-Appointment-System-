import 'package:equatable/equatable.dart';

class FacilitySummary extends Equatable {
  const FacilitySummary({
    required this.facilityId,
    required this.name,
    required this.facilityType,
    required this.city,
    required this.address,
    required this.approvalPolicy,
    required this.averageRating,
    this.subCity,
    this.latitude,
    this.longitude,
    this.distanceKm,
    this.operatingHours,
    this.phone,
    this.email,
    this.services,
    this.about,
    this.verificationStatus,
    this.isActive,
    this.region,
    this.doctorCount,
    this.nameAmharic,
    this.efdaLicenseNumber,
    this.logoUrl,
    this.coverImageUrl,
  });

  final String facilityId;
  final String name;
  final String facilityType;
  final String city;
  final String? subCity;
  final String address;
  final String approvalPolicy;
  final double averageRating;
  final double? latitude;
  final double? longitude;
  final double? distanceKm;
  final String? operatingHours;
  final String? phone;
  final String? email;
  final String? services;
  final String? about;
  final String? verificationStatus;
  final bool? isActive;
  final String? region;
  final int? doctorCount;
  final String? nameAmharic;
  final String? efdaLicenseNumber;
  final String? logoUrl;
  final String? coverImageUrl;

  factory FacilitySummary.fromJson(Map<String, dynamic> json) {
    return FacilitySummary(
      facilityId: json['facilityId'] as String,
      name: json['name'] as String,
      facilityType: json['facilityType'] as String,
      city: json['city'] as String,
      subCity: json['subCity'] as String?,
      address: json['address'] as String,
      approvalPolicy: (json['approvalPolicy'] as String?) ?? 'MANUAL',
      averageRating: ((json['averageRating'] as num?) ?? 0).toDouble(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      operatingHours: json['operatingHours'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      services: json['services'] as String?,
      about: json['about'] as String?,
      verificationStatus: json['verificationStatus'] as String?,
      isActive: json['isActive'] as bool?,
      region: json['region'] as String?,
      doctorCount: (json['doctorCount'] as num?)?.toInt(),
      nameAmharic: json['nameAmharic'] as String?,
      efdaLicenseNumber: json['efdaLicenseNumber'] as String?,
      logoUrl: json['logoUrl'] as String?,
      coverImageUrl: json['coverImageUrl'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    facilityId,
    name,
    email,
    facilityType,
    city,
    subCity,
    address,
    approvalPolicy,
    averageRating,
    latitude,
    longitude,
    distanceKm,
    verificationStatus,
    isActive,
    region,
    doctorCount,
    nameAmharic,
    efdaLicenseNumber,
    logoUrl,
    coverImageUrl,
  ];
}

class DoctorSummary extends Equatable {
  const DoctorSummary({
    required this.doctorId,
    required this.facilityId,
    required this.fullName,
    required this.consultationFeeEtb,
    required this.spokenLanguages,
    this.qualification,
    this.bio,
    this.profilePictureUrl,
  });

  final String doctorId;
  final String facilityId;
  final String fullName;
  final String? qualification;
  final double consultationFeeEtb;
  final String spokenLanguages;
  final String? bio;
  final String? profilePictureUrl;

  factory DoctorSummary.fromJson(Map<String, dynamic> json) {
    return DoctorSummary(
      doctorId: json['doctorId'] as String,
      facilityId: json['facilityId'] as String,
      fullName: json['fullName'] as String,
      qualification: json['qualification'] as String?,
      consultationFeeEtb: ((json['consultationFeeEtb'] as num?) ?? 0)
          .toDouble(),
      spokenLanguages:
          (json['spokenLanguages'] as String?) ?? 'English, Amharic',
      bio: json['bio'] as String?,
      profilePictureUrl: json['profilePictureUrl'] as String?,
    );
  }

  @override
  List<Object?> get props => [
    doctorId,
    facilityId,
    fullName,
    qualification,
    consultationFeeEtb,
    spokenLanguages,
  ];
}

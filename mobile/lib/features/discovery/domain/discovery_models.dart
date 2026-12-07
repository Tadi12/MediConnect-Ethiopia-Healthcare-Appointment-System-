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
    );
  }

  @override
  List<Object?> get props => [
        facilityId,
        name,
        facilityType,
        city,
        subCity,
        address,
        approvalPolicy,
        averageRating,
        latitude,
        longitude,
        distanceKm,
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
  });

  final String doctorId;
  final String facilityId;
  final String fullName;
  final String? qualification;
  final double consultationFeeEtb;
  final String spokenLanguages;

  factory DoctorSummary.fromJson(Map<String, dynamic> json) {
    return DoctorSummary(
      doctorId: json['doctorId'] as String,
      facilityId: json['facilityId'] as String,
      fullName: json['fullName'] as String,
      qualification: json['qualification'] as String?,
      consultationFeeEtb: ((json['consultationFeeEtb'] as num?) ?? 0).toDouble(),
      spokenLanguages: (json['spokenLanguages'] as String?) ?? 'English, Amharic',
    );
  }

  @override
  List<Object?> get props =>
      [doctorId, facilityId, fullName, qualification, consultationFeeEtb, spokenLanguages];
}

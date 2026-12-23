// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';

import 'location.dart';
import 'nominee.dart';
import 'id_proof.dart';

part 'customer.freezed.dart';
part 'customer.g.dart';

@freezed
abstract class Customer with _$Customer {
  const factory Customer({
    required String id,
    required String customerCode,
    required String name,
    required String phone,
    String? alternatePhone,
    required String address,
    String? landmark,
    @JsonKey(name: 'profile_url') String? profileUrl,
    String? locationUrl,
    Location? location,
    @Default([]) List<Nominee> nominees,
    @Default([]) List<IdProof> idProofs,
    required String weekdayId,
    required String placeId,
    required String areaId,
    required String status, // 'ACTIVE' or 'INACTIVE' or 'DO_NOT_VISIT'
    String? dob,
    String? occupation,
    String? residenceType, // 'OWN' or 'RENTED'
    int? yearsAtAddress,
    @Default([]) List<String> placePhotos,
    String? notes,
    @Default(0) int credit,
  }) = _Customer;

  factory Customer.fromJson(Map<String, dynamic> json) => _$CustomerFromJson(json);
}

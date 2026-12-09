class CourierProfile {
  final String id;
  final String userId;
  final String? vehicleType;
  final String? vehiclePlate;
  final bool available;
  final String verificationStatus;

  const CourierProfile({
    required this.id,
    required this.userId,
    this.vehicleType,
    this.vehiclePlate,
    required this.available,
    required this.verificationStatus,
  });

  bool get isApproved => verificationStatus == 'aprobado';
}

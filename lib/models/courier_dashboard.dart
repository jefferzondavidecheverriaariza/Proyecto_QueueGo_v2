import '../core/constants/app_constants.dart';

/// Resumen operativo del repartidor (función courier_get_dashboard).
class CourierDashboardData {
  final bool available;
  final String verificationStatus;
  final String? vehicleType;
  final String? vehiclePlate;
  final String? passId;
  final bool passPaid;
  final double passAmount;
  final String? passReference;
  final int activeServices;
  final int completedToday;
  final double earningsToday;
  final String? qrImagePath;
  final String? qrProvider;
  final String? qrReference;
  final double? rating;
  final int ratingCount;

  const CourierDashboardData({
    required this.available,
    required this.verificationStatus,
    this.vehicleType,
    this.vehiclePlate,
    this.passId,
    required this.passPaid,
    required this.passAmount,
    this.passReference,
    required this.activeServices,
    required this.completedToday,
    required this.earningsToday,
    this.qrImagePath,
    this.qrProvider,
    this.qrReference,
    this.rating,
    this.ratingCount = 0,
  });

  bool get isApproved => verificationStatus == Verification.aprobado;

  /// Puede recibir servicios: aprobado y con el pase de hoy pagado.
  bool get canReceiveServices => isApproved && passPaid;

  bool get passReported => !passPaid && (passReference ?? '').isNotEmpty;
}

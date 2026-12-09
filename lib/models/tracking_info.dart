/// Información de seguimiento de un servicio (función service_tracking_info).
class TrackingInfo {
  final String? courierName;
  final String? courierPhone;
  final String? vehicleType;
  final String? vehiclePlate;
  final String? courierQrPath;
  final String? courierQrProvider;
  final String? courierQrReference;
  final double? courierLatitude;
  final double? courierLongitude;
  final DateTime? locationUpdatedAt;
  final double? courierRating;
  final int courierRatingCount;
  final bool ratingSubmitted;

  /// Solo lo recibe el solicitante (y Central).
  final String? deliveryCode;

  const TrackingInfo({
    this.courierName,
    this.courierPhone,
    this.vehicleType,
    this.vehiclePlate,
    this.courierQrPath,
    this.courierQrProvider,
    this.courierQrReference,
    this.courierLatitude,
    this.courierLongitude,
    this.locationUpdatedAt,
    this.courierRating,
    this.courierRatingCount = 0,
    this.ratingSubmitted = false,
    this.deliveryCode,
  });

  bool get hasCourier => courierName != null;
  bool get hasLocation => courierLatitude != null && courierLongitude != null;
}

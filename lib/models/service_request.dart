import '../core/constants/app_constants.dart';

class ServiceRequest {
  final String id;
  final String requesterId;
  final String requesterType;
  final String deliveryServiceId;
  final String? serviceName;
  final String pickupAddress;
  final String? pickupContactName;
  final double pickupLatitude;
  final double pickupLongitude;
  final String deliveryAddress;
  final String? deliveryContactName;
  final double deliveryLatitude;
  final double deliveryLongitude;
  final double distanceKm;
  final int durationMinutes;
  final double servicePrice;
  final String? notes;
  final String status;
  final String paymentStatus;
  final String? paymentMethod;
  final String? paymentReference;
  final DateTime? paidAt;
  final DateTime createdAt;

  const ServiceRequest({
    required this.id,
    required this.requesterId,
    required this.requesterType,
    required this.deliveryServiceId,
    this.serviceName,
    required this.pickupAddress,
    this.pickupContactName,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.deliveryAddress,
    this.deliveryContactName,
    required this.deliveryLatitude,
    required this.deliveryLongitude,
    required this.distanceKm,
    required this.durationMinutes,
    required this.servicePrice,
    this.notes,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod,
    this.paymentReference,
    this.paidAt,
    required this.createdAt,
  });

  bool get isActive => ServiceStatus.isActive(status);
  bool get isCompleted => status == ServiceStatus.completado;
  bool get isCancelled => status == ServiceStatus.cancelado;

  factory ServiceRequest.fromMap(Map<String, dynamic> map) {
    final service = map['delivery_services'];

    return ServiceRequest(
      id: map['id'] as String,
      requesterId: map['requester_id'] as String,
      requesterType: map['requester_type'] as String,
      deliveryServiceId: map['delivery_service_id'] as String,
      serviceName: service is Map
          ? service['name'] as String?
          : map['service_name'] as String?,
      pickupAddress: map['pickup_address'] as String,
      pickupContactName: map['pickup_contact_name'] as String?,
      pickupLatitude: (map['pickup_latitude'] as num).toDouble(),
      pickupLongitude: (map['pickup_longitude'] as num).toDouble(),
      deliveryAddress: map['delivery_address'] as String,
      deliveryContactName: map['delivery_contact_name'] as String?,
      deliveryLatitude: (map['delivery_latitude'] as num).toDouble(),
      deliveryLongitude: (map['delivery_longitude'] as num).toDouble(),
      distanceKm: (map['distance_km'] as num?)?.toDouble() ?? 0,
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 0,
      servicePrice: (map['service_price'] as num?)?.toDouble() ?? 0,
      notes: map['notes'] as String?,
      status: map['status'] as String? ?? ServiceStatus.pendiente,
      paymentStatus: map['payment_status'] as String? ?? 'pendiente',
      paymentMethod: map['payment_method'] as String?,
      paymentReference: map['payment_reference'] as String?,
      paidAt: map['paid_at'] != null
          ? DateTime.parse(map['paid_at'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

import '../../../models/admin_models.dart';
import '../../../models/app_notification.dart';
import '../../../models/business_profile.dart';
import '../../../models/courier_dashboard.dart';
import '../../../models/courier_profile.dart';
import '../../../models/courier_service.dart';
import '../../../models/customer_address.dart';
import '../../../models/delivery_service.dart';
import '../../../models/payment_method.dart';
import '../../../models/profile.dart';
import '../../../models/service_request.dart';
import '../../../models/tracking_info.dart';

/// ADAPTER: traduce el JSON de Supabase (Map) al modelo de dominio de Dart.
/// Los repositorios y las pantallas nunca interpretan columnas SQL directamente.
abstract class ModelAdapter<T> {
  const ModelAdapter();

  T fromMap(Map<String, dynamic> map);

  List<T> fromList(Object? rows) {
    if (rows is! List) return <T>[];
    return rows
        .map((row) => fromMap(Map<String, dynamic>.from(row as Map)))
        .toList();
  }
}

double _num(Object? value, [double fallback = 0]) =>
    (value as num?)?.toDouble() ?? fallback;

int _int(Object? value, [int fallback = 0]) =>
    (value as num?)?.toInt() ?? fallback;

class ProfileAdapter extends ModelAdapter<Profile> {
  const ProfileAdapter();

  @override
  Profile fromMap(Map<String, dynamic> map) => Profile(
    id: map['id'] as String,
    fullName: (map['full_name'] as String?) ?? '',
    documentType: map['document_type'] as String?,
    documentNumber: map['document_number'] as String?,
    phone: map['phone'] as String?,
    email: (map['email'] as String?) ?? '',
    role: (map['role'] as String?) ?? '',
    avatarUrl: map['avatar_url'] as String?,
    active: (map['active'] as bool?) ?? true,
  );
}

class AddressAdapter extends ModelAdapter<CustomerAddress> {
  const AddressAdapter();

  @override
  CustomerAddress fromMap(Map<String, dynamic> map) => CustomerAddress(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    label: (map['label'] as String?) ?? 'Dirección',
    address: (map['address'] as String?) ?? '',
    latitude: _num(map['latitude']),
    longitude: _num(map['longitude']),
    isDefault: (map['is_default'] as bool?) ?? false,
  );
}

class PaymentMethodAdapter extends ModelAdapter<PaymentMethod> {
  const PaymentMethodAdapter();

  @override
  PaymentMethod fromMap(Map<String, dynamic> map) => PaymentMethod(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    kind: (map['kind'] as String?) ?? 'efectivo',
    label: (map['label'] as String?) ?? '',
    provider: map['provider'] as String?,
    isDefault: (map['is_default'] as bool?) ?? false,
  );
}

class NotificationAdapter extends ModelAdapter<AppNotification> {
  const NotificationAdapter();

  @override
  AppNotification fromMap(Map<String, dynamic> map) => AppNotification(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    title: (map['title'] as String?) ?? '',
    body: (map['body'] as String?) ?? '',
    type: map['type'] as String?,
    serviceRequestId: map['service_request_id'] as String?,
    conversationId: map['conversation_id'] as String?,
    read: (map['is_read'] as bool?) ?? false,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

class DeliveryServiceAdapter extends ModelAdapter<DeliveryService> {
  const DeliveryServiceAdapter();

  @override
  DeliveryService fromMap(Map<String, dynamic> map) => DeliveryService(
    id: map['id'] as String,
    name: (map['name'] as String?) ?? '',
    description: map['description'] as String?,
    priceMode: (map['price_mode'] as String?) ?? '',
    basePrice: _num(map['base_price']),
    pricePerKm: _num(map['price_per_km']),
    includedMinutes: _int(map['included_minutes']),
    extraIntervalMinutes: _int(map['extra_interval_minutes']),
    extraIntervalPrice: _num(map['extra_interval_price']),
    isActive: (map['is_active'] as bool?) ?? true,
  );
}

class ServiceRequestAdapter extends ModelAdapter<ServiceRequest> {
  const ServiceRequestAdapter();

  @override
  ServiceRequest fromMap(Map<String, dynamic> map) =>
      ServiceRequest.fromMap(map);
}

class CourierProfileAdapter extends ModelAdapter<CourierProfile> {
  const CourierProfileAdapter();

  @override
  CourierProfile fromMap(Map<String, dynamic> map) => CourierProfile(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    vehicleType: map['vehicle_type'] as String?,
    vehiclePlate: map['vehicle_plate'] as String?,
    available: (map['available'] as bool?) ?? false,
    verificationStatus: (map['verification_status'] as String?) ?? 'pendiente',
  );
}

class BusinessProfileAdapter extends ModelAdapter<BusinessProfile> {
  const BusinessProfileAdapter();

  @override
  BusinessProfile fromMap(Map<String, dynamic> map) => BusinessProfile(
    id: map['id'] as String,
    userId: map['user_id'] as String,
    nit: map['nit'] as String?,
    legalName: (map['legal_name'] as String?) ?? '',
    commercialName: map['commercial_name'] as String?,
    address: map['address'] as String?,
    description: map['description'] as String?,
    logoUrl: map['logo_url'] as String?,
    verificationStatus: (map['verification_status'] as String?) ?? 'pendiente',
  );
}

// ------------------------------------------------------------------
// Adapters para las respuestas JSON de las funciones RPC
// ------------------------------------------------------------------

DateTime? _date(Object? value) =>
    value == null ? null : DateTime.tryParse(value.toString());

class CourierDashboardAdapter extends ModelAdapter<CourierDashboardData> {
  const CourierDashboardAdapter();

  @override
  CourierDashboardData fromMap(Map<String, dynamic> map) =>
      CourierDashboardData(
        available: (map['available'] as bool?) ?? false,
        verificationStatus:
            (map['verification_status'] as String?) ?? 'pendiente',
        vehicleType: map['vehicle_type'] as String?,
        vehiclePlate: map['vehicle_plate'] as String?,
        passId: map['pass_id'] as String?,
        passPaid: (map['pass_paid'] as bool?) ?? false,
        passAmount: _num(map['pass_amount']),
        passReference: map['pass_reference'] as String?,
        activeServices: _int(map['active_services']),
        completedToday: _int(map['completed_today']),
        earningsToday: _num(map['earnings_today']),
        qrImagePath: map['qr_image_path'] as String?,
        qrProvider: map['qr_provider'] as String?,
        qrReference: map['qr_reference'] as String?,
        rating: (map['rating'] as num?)?.toDouble(),
        ratingCount: _int(map['rating_count']),
      );
}

class CourierServiceAdapter extends ModelAdapter<CourierService> {
  const CourierServiceAdapter();

  @override
  CourierService fromMap(Map<String, dynamic> map) => CourierService(
    request: ServiceRequest.fromMap(map),
    requesterName: map['requester_name'] as String?,
    requesterPhone: map['requester_phone'] as String?,
    acceptedAt: _date(map['accepted_at']),
  );
}

class TrackingInfoAdapter extends ModelAdapter<TrackingInfo> {
  const TrackingInfoAdapter();

  @override
  TrackingInfo fromMap(Map<String, dynamic> map) => TrackingInfo(
    courierName: map['courier_name'] as String?,
    courierPhone: map['courier_phone'] as String?,
    vehicleType: map['vehicle_type'] as String?,
    vehiclePlate: map['vehicle_plate'] as String?,
    courierQrPath: map['qr_image_path'] as String?,
    courierQrProvider: map['qr_provider'] as String?,
    courierQrReference: map['qr_reference'] as String?,
    courierLatitude: (map['courier_latitude'] as num?)?.toDouble(),
    courierLongitude: (map['courier_longitude'] as num?)?.toDouble(),
    locationUpdatedAt: _date(map['location_updated_at']),
    courierRating: (map['courier_rating'] as num?)?.toDouble(),
    courierRatingCount: _int(map['courier_rating_count']),
    ratingSubmitted: (map['rating_submitted'] as bool?) ?? false,
    deliveryCode: map['delivery_code'] as String?,
  );
}

class AdminStatsAdapter extends ModelAdapter<AdminStats> {
  const AdminStatsAdapter();

  @override
  AdminStats fromMap(Map<String, dynamic> map) => AdminStats(
    users: _int(map['users']),
    clients: _int(map['clients']),
    businesses: _int(map['businesses']),
    couriers: _int(map['couriers']),
    services: _int(map['services']),
    active: _int(map['active']),
    completed: _int(map['completed']),
    cancelled: _int(map['cancelled']),
    revenue: _num(map['revenue']),
    couriersAvailable: _int(map['couriers_available']),
    couriersBusy: _int(map['couriers_busy']),
    pendingApprovals: _int(map['pending_approvals']),
    openIncidents: _int(map['open_incidents']),
  );
}

class AdminUserAdapter extends ModelAdapter<AdminUser> {
  const AdminUserAdapter();

  @override
  AdminUser fromMap(Map<String, dynamic> map) => AdminUser(
    id: map['id'] as String,
    fullName: (map['full_name'] as String?) ?? '',
    email: (map['email'] as String?) ?? '',
    phone: map['phone'] as String?,
    role: (map['role'] as String?) ?? '',
    active: (map['active'] as bool?) ?? true,
    roleProfileId: map['role_profile_id'] as String?,
    verificationStatus: map['verification_status'] as String?,
    businessName: map['business_name'] as String?,
    vehicle: map['vehicle'] as String?,
    address: map['address'] as String?,
    serviceCount: _int(map['service_count']),
    courierRating: _num(map['courier_rating']),
    courierRatingCount: _int(map['courier_rating_count']),
  );
}

class AdminServiceAdapter extends ModelAdapter<AdminService> {
  const AdminServiceAdapter();

  @override
  AdminService fromMap(Map<String, dynamic> map) => AdminService(
    id: map['id'] as String,
    serviceName: (map['service_name'] as String?) ?? 'Servicio',
    status: (map['status'] as String?) ?? '',
    paymentStatus: (map['payment_status'] as String?) ?? '',
    paymentMethod: map['payment_method'] as String?,
    price: _num(map['service_price']),
    distanceKm: _num(map['distance_km']),
    pickupAddress: (map['pickup_address'] as String?) ?? '',
    deliveryAddress: (map['delivery_address'] as String?) ?? '',
    requesterName: (map['requester_name'] as String?) ?? '',
    requesterType: (map['requester_type'] as String?) ?? '',
    courierName: map['courier_name'] as String?,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

class AdminCourierAdapter extends ModelAdapter<AdminCourier> {
  const AdminCourierAdapter();

  @override
  AdminCourier fromMap(Map<String, dynamic> map) => AdminCourier(
    id: map['id'] as String,
    name: (map['name'] as String?) ?? '',
    available: (map['available'] as bool?) ?? false,
    activeServices: _int(map['active_services']),
    passStatus: map['pass_status'] as String?,
    passId: map['pass_id'] as String?,
    passReference: map['pass_reference'] as String?,
    latitude: (map['latitude'] as num?)?.toDouble(),
    longitude: (map['longitude'] as num?)?.toDouble(),
    locationUpdatedAt: _date(map['location_updated_at']),
    verificationStatus: (map['verification_status'] as String?) ?? 'pendiente',
  );
}

class IncidentAdapter extends ModelAdapter<Incident> {
  const IncidentAdapter();

  @override
  Incident fromMap(Map<String, dynamic> map) => Incident(
    id: map['id'] as String,
    serviceRequestId: map['service_request_id'] as String?,
    reporterName: (map['reporter_name'] as String?) ?? '',
    description: (map['description'] as String?) ?? '',
    status: (map['status'] as String?) ?? 'abierta',
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

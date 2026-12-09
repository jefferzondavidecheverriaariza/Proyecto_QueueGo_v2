/// Modelos de lectura para el panel de Central.

class AdminStats {
  final int users;
  final int clients;
  final int businesses;
  final int couriers;
  final int services;
  final int active;
  final int completed;
  final int cancelled;
  final double revenue;
  final int couriersAvailable;
  final int couriersBusy;
  final int pendingApprovals;
  final int openIncidents;

  const AdminStats({
    required this.users,
    required this.clients,
    required this.businesses,
    required this.couriers,
    required this.services,
    required this.active,
    required this.completed,
    required this.cancelled,
    required this.revenue,
    required this.couriersAvailable,
    required this.couriersBusy,
    required this.pendingApprovals,
    required this.openIncidents,
  });
}

class AdminUser {
  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final bool active;

  /// Id de courier_profiles / business_profiles (null para clientes).
  final String? roleProfileId;
  final String? verificationStatus;
  final String? businessName;
  final String? vehicle;
  final String? address;
  final int serviceCount;
  final double courierRating;
  final int courierRatingCount;

  const AdminUser({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.role,
    required this.active,
    this.roleProfileId,
    this.verificationStatus,
    this.businessName,
    this.vehicle,
    this.address,
    this.serviceCount = 0,
    this.courierRating = 0,
    this.courierRatingCount = 0,
  });
}

class AdminService {
  final String id;
  final String serviceName;
  final String status;
  final String paymentStatus;
  final String? paymentMethod;
  final double price;
  final double distanceKm;
  final String pickupAddress;
  final String deliveryAddress;
  final String requesterName;
  final String requesterType;
  final String? courierName;
  final DateTime createdAt;

  const AdminService({
    required this.id,
    required this.serviceName,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod,
    required this.price,
    required this.distanceKm,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.requesterName,
    required this.requesterType,
    this.courierName,
    required this.createdAt,
  });
}

class AdminCourier {
  final String id;
  final String name;
  final bool available;
  final int activeServices;
  final String? passStatus;
  final String? passId;
  final String? passReference;
  final double? latitude;
  final double? longitude;
  final DateTime? locationUpdatedAt;
  final String verificationStatus;

  const AdminCourier({
    required this.id,
    required this.name,
    required this.available,
    required this.activeServices,
    this.passStatus,
    this.passId,
    this.passReference,
    this.latitude,
    this.longitude,
    this.locationUpdatedAt,
    required this.verificationStatus,
  });
}

class Incident {
  final String id;
  final String? serviceRequestId;
  final String reporterName;
  final String description;
  final String status;
  final DateTime createdAt;

  const Incident({
    required this.id,
    this.serviceRequestId,
    required this.reporterName,
    required this.description,
    required this.status,
    required this.createdAt,
  });

  bool get isOpen => status == 'abierta';
}

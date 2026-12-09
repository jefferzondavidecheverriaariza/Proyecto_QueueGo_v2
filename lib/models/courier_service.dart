import 'service_request.dart';

/// Servicio asignado a un repartidor (con datos de contacto del solicitante).
class CourierService {
  final ServiceRequest request;
  final String? requesterName;
  final String? requesterPhone;
  final DateTime? acceptedAt;

  const CourierService({
    required this.request,
    this.requesterName,
    this.requesterPhone,
    this.acceptedAt,
  });
}

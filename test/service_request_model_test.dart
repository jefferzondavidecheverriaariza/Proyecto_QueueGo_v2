import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/models/service_request.dart';

Map<String, dynamic> _requestRow({
  String? pickupContactName,
  String? deliveryContactName,
  bool includeContactFields = true,
}) {
  return {
    'id': 'request-id',
    'requester_id': 'requester-id',
    'requester_type': 'cliente',
    'delivery_service_id': 'service-id',
    'pickup_address': 'Dirección de recogida',
    if (includeContactFields) 'pickup_contact_name': pickupContactName,
    'pickup_latitude': 1.0,
    'pickup_longitude': 2.0,
    'delivery_address': 'Dirección de entrega',
    if (includeContactFields) 'delivery_contact_name': deliveryContactName,
    'delivery_latitude': 3.0,
    'delivery_longitude': 4.0,
    'distance_km': 5.0,
    'duration_minutes': 10,
    'service_price': 1000,
    'status': 'pendiente',
    'payment_status': 'pendiente',
    'created_at': '2026-12-09T00:00:00.000Z',
  };
}

void main() {
  test('lee nombres de contacto guardados en la solicitud', () {
    final request = ServiceRequest.fromMap(
      _requestRow(pickupContactName: 'Ana', deliveryContactName: 'Luis'),
    );

    expect(request.pickupContactName, 'Ana');
    expect(request.deliveryContactName, 'Luis');
  });

  test('acepta solicitudes antiguas sin nombres de contacto', () {
    final request = ServiceRequest.fromMap(
      _requestRow(includeContactFields: false),
    );

    expect(request.pickupContactName, isNull);
    expect(request.deliveryContactName, isNull);
  });
}

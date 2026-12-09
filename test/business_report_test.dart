import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/core/constants/app_constants.dart';
import 'package:queuego/models/service_request.dart';
import 'package:queuego/patterns/structural/facade/business_facade.dart';

ServiceRequest _request({
  required DateTime createdAt,
  required String status,
  required double price,
  String name = 'Mensajería',
}) {
  return ServiceRequest(
    id: createdAt.toIso8601String(),
    requesterId: 'u',
    requesterType: 'negocio',
    deliveryServiceId: 's',
    serviceName: name,
    pickupAddress: 'A',
    pickupLatitude: 0,
    pickupLongitude: 0,
    deliveryAddress: 'B',
    deliveryLatitude: 0,
    deliveryLongitude: 0,
    distanceKm: 1,
    durationMinutes: 10,
    servicePrice: price,
    status: status,
    paymentStatus: 'pagado',
    createdAt: createdAt,
  );
}

void main() {
  test('reporte del negocio: gasto mensual, estados y tipos', () {
    final now = DateTime(2026, 11, 20);

    final report = BusinessFacade.buildReport([
      _request(createdAt: DateTime(2026, 11, 2), status: ServiceStatus.completado, price: 5000),
      _request(createdAt: DateTime(2026, 11, 5), status: ServiceStatus.cancelado, price: 5000),
      _request(createdAt: DateTime(2026, 11, 9), status: ServiceStatus.asignado, price: 7000, name: 'Pago de facturas'),
      _request(createdAt: DateTime(2026, 10, 15), status: ServiceStatus.completado, price: 10000),
    ], now);

    expect(report.total, 4);
    expect(report.completed, 2);
    expect(report.cancelled, 1);
    expect(report.active, 1);
    expect(report.months.length, 6);
    expect(report.monthSpend, 12000); // 5.000 + 7.000 (el cancelado no suma)
    expect(report.totalSpend, 22000);
    expect(report.byType['Mensajería'], 3);
    expect(report.byType['Pago de facturas'], 1);
  });
}

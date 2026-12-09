import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/core/constants/app_constants.dart';
import 'package:queuego/models/delivery_service.dart';
import 'package:queuego/patterns/creational/abstract_factory/menu_factory.dart';
import 'package:queuego/patterns/creational/factory_method/service_factory.dart';

DeliveryService _named(String name) => DeliveryService(
  id: name,
  name: name,
  priceMode: '',
  basePrice: 0,
  pricePerKm: 0,
  includedMinutes: 0,
  extraIntervalMinutes: 0,
  extraIntervalPrice: 0,
  isActive: true,
);

void main() {
  group('Factory Method de servicios', () {
    test('cada servicio obtiene sus etiquetas', () {
      final pickup = ServiceTypeFactory.fromService(
        _named('Recoger y entregar'),
      );
      final bills = ServiceTypeFactory.fromService(_named('Pago de facturas'));
      final deposit = ServiceTypeFactory.fromService(_named('Consignaciones'));

      expect(pickup.pickupLabel, 'Dirección de recogida');
      expect(pickup.requiresRecipientName, isTrue);
      expect(bills.deliveryLabel, contains('pago'));
      expect(bills.requiresRecipientName, isFalse);
      expect(deposit.deliveryLabel, contains('Banco'));
      expect(deposit.requiresRecipientName, isFalse);
    });

    test('un servicio desconocido usa el creador genérico', () {
      final other = ServiceTypeFactory.fromService(_named('Algo nuevo'));
      expect(other.pickupLabel, 'Dirección de recogida');
      expect(other.requiresRecipientName, isFalse);
    });

    test('un servicio legado de mensajería usa recoger y entregar', () {
      final legacy = ServiceTypeFactory.fromService(_named('Mensajería'));

      expect(legacy.pickupLabel, 'Dirección de recogida');
      expect(legacy.deliveryLabel, 'Dirección de entrega');
    });
  });

  group('Abstract Factory por rol', () {
    test('el cliente tiene exactamente 4 destinos', () {
      final items = RoleUiFactory.forRole(Roles.cliente).createNavigation();
      expect(items.map((i) => i.label), [
        'Inicio',
        'Servicios',
        'Actividad',
        'Perfil',
      ]);
    });

    test('cada rol crea su propia familia', () {
      expect(RoleUiFactory.forRole(Roles.negocio), isA<BusinessUiFactory>());
      expect(RoleUiFactory.forRole(Roles.repartidor), isA<CourierUiFactory>());
      expect(RoleUiFactory.forRole(Roles.central), isA<CentralUiFactory>());
      expect(RoleUiFactory.forRole(Roles.negocio).createNavigation().length, 5);
      expect(
        RoleUiFactory.forRole(
          Roles.central,
        ).createNavigation().map((item) => item.label),
        ['Panel', 'Usuarios', 'Servicios', 'Mapa', 'Configuración'],
      );
    });
  });

  test('el registro público solo permite clientes y negocios', () {
    expect(AccountTypes.publicRoles, [Roles.cliente, Roles.negocio]);
  });

  test('el estado aceptado no se muestra como un paso separado al cliente', () {
    expect(ServiceStatus.label(ServiceStatus.aceptado), 'Repartidor asignado');
    expect(ServiceStatus.label(ServiceStatus.enCamino), 'En camino a recoger');
  });
}

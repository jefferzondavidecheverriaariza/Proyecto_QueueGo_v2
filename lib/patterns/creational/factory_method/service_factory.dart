import 'package:flutter/material.dart';

import '../../../models/delivery_service.dart';

/// Producto: comportamiento de interfaz propio de cada tipo de servicio.
class ServiceType {
  final DeliveryService data;
  final IconData icon;
  final String pickupLabel;
  final String deliveryLabel;
  final String notesHint;
  final bool requiresRecipientName;

  const ServiceType({
    required this.data,
    required this.icon,
    required this.pickupLabel,
    required this.deliveryLabel,
    required this.notesHint,
    this.requiresRecipientName = false,
  });
}

/// FACTORY METHOD: cada creador decide cómo construir su [ServiceType].
/// Agregar un servicio nuevo = crear otro creador y registrarlo (sin tocar pantallas).
abstract class ServiceTypeCreator {
  const ServiceTypeCreator();

  /// Palabras clave (en minúscula, sin tildes) para reconocer el servicio.
  bool matches(String normalizedName);

  /// Factory Method.
  ServiceType create(DeliveryService data);
}

class PickupDeliveryCreator extends ServiceTypeCreator {
  const PickupDeliveryCreator();

  @override
  bool matches(String name) => name.contains('recoger');

  @override
  ServiceType create(DeliveryService data) => ServiceType(
    data: data,
    icon: Icons.inventory_2_outlined,
    pickupLabel: 'Dirección de recogida',
    deliveryLabel: 'Dirección de entrega',
    notesHint: 'Qué se recoge y otras indicaciones para el servicio',
    requiresRecipientName: true,
  );
}

class BillPaymentCreator extends ServiceTypeCreator {
  const BillPaymentCreator();

  @override
  bool matches(String name) => name.contains('factura');

  @override
  ServiceType create(DeliveryService data) => ServiceType(
    data: data,
    icon: Icons.receipt_long_outlined,
    pickupLabel: 'Dirección donde está la factura',
    deliveryLabel: 'Dirección del lugar de pago',
    notesHint: 'Empresa, número de referencia y valor a pagar',
  );
}

class DepositCreator extends ServiceTypeCreator {
  const DepositCreator();

  @override
  bool matches(String name) => name.contains('consign');

  @override
  ServiceType create(DeliveryService data) => ServiceType(
    data: data,
    icon: Icons.account_balance_outlined,
    pickupLabel: 'Dirección donde se recoge el dinero',
    deliveryLabel: 'Banco o punto de consignación',
    notesHint: 'Banco, número de cuenta y valor a consignar',
  );
}

class PurchaseCreator extends ServiceTypeCreator {
  const PurchaseCreator();

  @override
  bool matches(String name) => name.contains('compra');

  @override
  ServiceType create(DeliveryService data) => ServiceType(
    data: data,
    icon: Icons.shopping_bag_outlined,
    pickupLabel: 'Dónde comprar',
    deliveryLabel: 'Dirección de entrega',
    notesHint: 'Lista de lo que debe comprar y presupuesto',
  );
}

class GenericServiceCreator extends ServiceTypeCreator {
  const GenericServiceCreator();

  @override
  bool matches(String name) => true;

  @override
  ServiceType create(DeliveryService data) => ServiceType(
    data: data,
    icon: Icons.local_shipping_outlined,
    pickupLabel: 'Dirección de recogida',
    deliveryLabel: 'Dirección de entrega',
    notesHint: 'Información adicional del servicio',
  );
}

/// Elige el creador correcto para un servicio del catálogo.
class ServiceTypeFactory {
  ServiceTypeFactory._();

  static const List<ServiceTypeCreator> _creators = [
    PickupDeliveryCreator(),
    BillPaymentCreator(),
    DepositCreator(),
    PurchaseCreator(),
    GenericServiceCreator(), // siempre al final (comodín)
  ];

  static ServiceType fromService(DeliveryService data) {
    final name = _normalize(data.name);
    final creator = _creators.firstWhere((c) => c.matches(name));
    return creator.create(data);
  }

  static String _normalize(String text) {
    const from = 'áéíóúüñ';
    const to = 'aeiouun';
    var result = text.toLowerCase();
    for (var i = 0; i < from.length; i++) {
      result = result.replaceAll(from[i], to[i]);
    }
    return result;
  }
}

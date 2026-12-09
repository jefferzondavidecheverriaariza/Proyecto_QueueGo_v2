import '../../../models/delivery_service.dart';

/// Resultado de una cotización (valor + explicación para mostrar al usuario).
class PriceQuote {
  final double amount;
  final String breakdown;

  const PriceQuote({required this.amount, required this.breakdown});
}

/// STRATEGY: cada tipo de tarifa es un algoritmo intercambiable.
/// El precio FINAL siempre lo calcula el servidor (create_service_request);
/// esta cotización es la vista previa que ve el usuario antes de confirmar.
abstract class PricingStrategy {
  PriceQuote calculate({
    required DeliveryService service,
    required double distanceKm,
    required int estimatedMinutes,
  });
}

/// Tarifa fija (ej. Recoger y entregar, Pago de facturas).
class FixedPriceStrategy implements PricingStrategy {
  const FixedPriceStrategy();

  @override
  PriceQuote calculate({
    required DeliveryService service,
    required double distanceKm,
    required int estimatedMinutes,
  }) {
    return PriceQuote(amount: service.basePrice, breakdown: 'Tarifa fija');
  }
}

/// Tarifa base + valor por kilómetro.
class DistancePriceStrategy implements PricingStrategy {
  const DistancePriceStrategy();

  @override
  PriceQuote calculate({
    required DeliveryService service,
    required double distanceKm,
    required int estimatedMinutes,
  }) {
    final amount = service.basePrice + (service.pricePerKm * distanceKm);
    return PriceQuote(amount: amount, breakdown: 'Tarifa base + distancia');
  }
}

/// Tarifa base con tiempo incluido + cargo por cada intervalo iniciado
/// (ej. Consignaciones y Compras: 60 min incluidos, +$1.000 cada 20 min).
class TimedPriceStrategy implements PricingStrategy {
  const TimedPriceStrategy();

  @override
  PriceQuote calculate({
    required DeliveryService service,
    required double distanceKm,
    required int estimatedMinutes,
  }) {
    final extraMinutes = estimatedMinutes - service.includedMinutes;
    var intervals = 0;

    if (extraMinutes > 0 && service.extraIntervalMinutes > 0) {
      intervals = (extraMinutes / service.extraIntervalMinutes).ceil();
    }

    final amount = service.basePrice + (intervals * service.extraIntervalPrice);

    return PriceQuote(
      amount: amount,
      breakdown: intervals == 0
          ? 'Incluye ${service.includedMinutes} min'
          : 'Incluye ${service.includedMinutes} min + $intervals '
                'intervalo(s) adicional(es)',
    );
  }
}

/// Selecciona la estrategia según los datos del servicio.
/// Abierto a extensión: basta con agregar una regla nueva a [_rules].
class PricingStrategySelector {
  PricingStrategySelector._();

  static final List<_Rule> _rules = [
    _Rule(
      matches: (s) => s.includedMinutes > 0 && s.extraIntervalPrice > 0,
      strategy: const TimedPriceStrategy(),
    ),
    _Rule(
      matches: (s) => s.pricePerKm > 0,
      strategy: const DistancePriceStrategy(),
    ),
  ];

  static PricingStrategy forService(DeliveryService service) {
    for (final rule in _rules) {
      if (rule.matches(service)) return rule.strategy;
    }
    return const FixedPriceStrategy();
  }
}

class _Rule {
  final bool Function(DeliveryService) matches;
  final PricingStrategy strategy;

  const _Rule({required this.matches, required this.strategy});
}

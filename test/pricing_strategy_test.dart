import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/models/delivery_service.dart';
import 'package:queuego/patterns/behavioral/strategy/pricing_strategy.dart';

DeliveryService _service({
  double base = 5000,
  double perKm = 0,
  int included = 0,
  int interval = 0,
  double extra = 0,
}) {
  return DeliveryService(
    id: '1',
    name: 'Servicio',
    priceMode: '',
    basePrice: base,
    pricePerKm: perKm,
    includedMinutes: included,
    extraIntervalMinutes: interval,
    extraIntervalPrice: extra,
    isActive: true,
  );
}

void main() {
  group('Strategy de tarifas', () {
    test('tarifa fija: Recoger y entregar / Pago de facturas', () {
      final service = _service(base: 5000);
      final strategy = PricingStrategySelector.forService(service);

      expect(strategy, isA<FixedPriceStrategy>());
      expect(
        strategy
            .calculate(service: service, distanceKm: 8, estimatedMinutes: 90)
            .amount,
        5000,
      );
    });

    test('tarifa por distancia: base + km', () {
      final service = _service(base: 3000, perKm: 500);
      final strategy = PricingStrategySelector.forService(service);

      expect(strategy, isA<DistancePriceStrategy>());
      expect(
        strategy
            .calculate(service: service, distanceKm: 4, estimatedMinutes: 10)
            .amount,
        5000,
      );
    });

    test(
      'tarifa por tiempo: 60 min incluidos, \$1.000 por intervalo de 20 min',
      () {
        final service = _service(
          base: 10000,
          included: 60,
          interval: 20,
          extra: 1000,
        );
        final strategy = PricingStrategySelector.forService(service);

        expect(strategy, isA<TimedPriceStrategy>());

        double price(int minutes) => strategy
            .calculate(
              service: service,
              distanceKm: 1,
              estimatedMinutes: minutes,
            )
            .amount;

        expect(price(45), 10000); // dentro del tiempo incluido
        expect(price(60), 10000); // límite exacto
        expect(price(61), 11000); // intervalo iniciado
        expect(price(80), 11000);
        expect(price(81), 12000);
      },
    );
  });
}

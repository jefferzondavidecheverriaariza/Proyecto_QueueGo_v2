import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/core/utils/formatters.dart';
import 'package:queuego/core/utils/geo_utils.dart';

void main() {
  test('formato de pesos colombianos', () {
    expect(Formatters.cop(0), '\$0');
    expect(Formatters.cop(5000), '\$5.000');
    expect(Formatters.cop(15000), '\$15.000');
    expect(Formatters.cop(1234567), '\$1.234.567');
  });

  test('minutos legibles', () {
    expect(Formatters.minutes(45), '45 min');
    expect(Formatters.minutes(60), '1 h');
    expect(Formatters.minutes(95), '1 h 35 min');
  });

  test('distancia Haversine', () {
    expect(GeoUtils.distanceKm(10.0, -73.0, 10.0, -73.0), closeTo(0, 0.001));
    // 0.01 grados de latitud ≈ 1.11 km
    expect(GeoUtils.distanceKm(10.00, -73.0, 10.01, -73.0), closeTo(1.11, 0.02));
  });
}

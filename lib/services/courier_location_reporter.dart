import 'dart:async';

import '../repositories/courier_repository.dart';
import 'location_service.dart';

/// Envía periódicamente la ubicación del repartidor mientras está disponible
/// (GPS en primer plano). Alimenta la asignación automática y el seguimiento.
class CourierLocationReporter {
  final LocationService _location;
  final CourierRepository _courier;
  final Duration interval;

  Timer? _timer;
  void Function(Object error)? _onError;
  bool _errorReported = false;

  CourierLocationReporter(
    this._location,
    this._courier, {
    this.interval = const Duration(seconds: 20),
  });

  bool get running => _timer != null;

  Future<void> start({void Function(Object error)? onError}) async {
    _onError = onError;
    _errorReported = false;

    if (_timer != null) return;

    await _tick();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  /// Envía la ubicación una vez (por ejemplo, al abrir la app).
  Future<void> pushNow() => _tick();

  Future<void> _tick() async {
    try {
      final point = await _location.currentPosition();
      await _courier.updateLocation(
        latitude: point.latitude,
        longitude: point.longitude,
      );
      _errorReported = false;
    } catch (e) {
      // Se avisa una sola vez para no molestar con el mismo error cada ciclo.
      if (!_errorReported) {
        _errorReported = true;
        _onError?.call(e);
      }
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}

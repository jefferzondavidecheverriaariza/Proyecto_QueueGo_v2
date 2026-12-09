import 'dart:async';

import '../../../core/constants/app_constants.dart';

/// Evento: el estado de un servicio cambió.
class ServiceStatusEvent {
  final String requestId;
  final String? previousStatus;
  final String status;
  final DateTime at;

  const ServiceStatusEvent({
    required this.requestId,
    required this.previousStatus,
    required this.status,
    required this.at,
  });
}

/// OBSERVER (observador).
abstract class ServiceStatusObserver {
  void onStatusChanged(ServiceStatusEvent event);
}

/// OBSERVER (sujeto): notifica a todos los observadores cuando cambia el estado.
/// Ejemplo visible: buscando -> asignado -> yendo a recoger -> en entrega -> completado.
class ServiceStatusSubject {
  final List<ServiceStatusObserver> _observers = [];
  final Map<String, String> _lastStatus = {};

  void attach(ServiceStatusObserver observer) {
    if (!_observers.contains(observer)) _observers.add(observer);
  }

  void detach(ServiceStatusObserver observer) {
    _observers.remove(observer);
  }

  /// Publica un estado; solo notifica si realmente cambió.
  /// El primer estado conocido se registra como base y no genera aviso.
  void publish(String requestId, String status) {
    final previous = _lastStatus[requestId];
    _lastStatus[requestId] = status;

    if (previous == null ||
        previous == status ||
        status == ServiceStatus.aceptado) {
      return;
    }

    final event = ServiceStatusEvent(
      requestId: requestId,
      previousStatus: previous,
      status: status,
      at: DateTime.now(),
    );

    for (final observer in List<ServiceStatusObserver>.of(_observers)) {
      observer.onStatusChanged(event);
    }
  }
}

/// Observador genérico basado en una función (por ejemplo, refrescar la UI).
class CallbackStatusObserver implements ServiceStatusObserver {
  final void Function(ServiceStatusEvent event) handler;

  const CallbackStatusObserver(this.handler);

  @override
  void onStatusChanged(ServiceStatusEvent event) => handler(event);
}

/// Observador que traduce el estado a un mensaje para el usuario (aviso en pantalla).
class InAppNotificationObserver implements ServiceStatusObserver {
  final void Function(String message) show;

  const InAppNotificationObserver(this.show);

  @override
  void onStatusChanged(ServiceStatusEvent event) {
    show(messageFor(event.status));
  }

  static String messageFor(String status) {
    switch (status) {
      case ServiceStatus.asignado:
        return 'Se asignó un repartidor a tu servicio.';
      case ServiceStatus.aceptado:
        return 'Se asignó un repartidor a tu servicio.';
      case ServiceStatus.enCamino:
        return 'El repartidor va en camino.';
      case ServiceStatus.recogido:
        return 'El repartidor va hacia el punto de entrega.';
      case ServiceStatus.enEntrega:
        return 'El repartidor va hacia el punto de entrega.';
      case ServiceStatus.completado:
        return 'Tu servicio fue entregado.';
      case ServiceStatus.cancelado:
        return 'Tu servicio fue cancelado.';
      default:
        return 'Tu servicio cambió de estado: ${ServiceStatus.label(status)}.';
    }
  }
}

/// Conecta una fuente de datos (consulta periódica) con el sujeto.
/// Desacoplado de Supabase: recibe una función que devuelve el estado actual.
class ServiceStatusWatcher {
  final ServiceStatusSubject subject;
  final Future<String?> Function(String requestId) fetchStatus;
  final Duration interval;

  Timer? _timer;
  String? _requestId;

  ServiceStatusWatcher({
    required this.subject,
    required this.fetchStatus,
    this.interval = const Duration(seconds: 8),
  });

  void start(String requestId) {
    if (_requestId == requestId && _timer != null) return;
    stop();
    _requestId = requestId;
    _tick();
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  Future<void> _tick() async {
    final id = _requestId;
    if (id == null) return;

    try {
      final status = await fetchStatus(id);
      if (status != null && _requestId == id) {
        subject.publish(id, status);
      }
    } catch (_) {
      // Se ignora: se reintentará en el siguiente ciclo.
    }
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _requestId = null;
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/core/constants/app_constants.dart';
import 'package:queuego/patterns/behavioral/observer/order_observer.dart';

void main() {
  group('Observer de estados del servicio', () {
    test('el primer estado conocido no notifica', () {
      final subject = ServiceStatusSubject();
      final events = <ServiceStatusEvent>[];
      subject.attach(CallbackStatusObserver(events.add));

      subject.publish('r1', ServiceStatus.pagado);

      expect(events, isEmpty);
    });

    test('notifica a todos los observadores cuando el estado cambia', () {
      final subject = ServiceStatusSubject();
      final a = <ServiceStatusEvent>[];
      final b = <ServiceStatusEvent>[];
      subject.attach(CallbackStatusObserver(a.add));
      subject.attach(CallbackStatusObserver(b.add));

      subject.publish('r1', ServiceStatus.pagado);
      subject.publish('r1', ServiceStatus.asignado);
      subject.publish('r1', ServiceStatus.asignado); // sin cambio
      subject.publish('r1', ServiceStatus.aceptado);

      expect(a.map((e) => e.status), [ServiceStatus.asignado]);
      expect(b.length, 1);
      expect(a.first.previousStatus, ServiceStatus.pagado);
    });

    test('un observador separado deja de recibir avisos', () {
      final subject = ServiceStatusSubject();
      final events = <ServiceStatusEvent>[];
      final observer = CallbackStatusObserver(events.add);

      subject.attach(observer);
      subject.publish('r1', ServiceStatus.pagado);
      subject.detach(observer);
      subject.publish('r1', ServiceStatus.asignado);

      expect(events, isEmpty);
    });

    test('mensajes para el usuario', () {
      expect(
        InAppNotificationObserver.messageFor(ServiceStatus.enCamino),
        contains('camino'),
      );
      expect(
        InAppNotificationObserver.messageFor(ServiceStatus.completado),
        contains('entregado'),
      );
    });
  });

  test('flujo real de estados', () {
    expect(ServiceStatus.label(ServiceStatus.pendiente), 'Buscando repartidor');
    expect(ServiceStatus.isActive(ServiceStatus.enEntrega), isTrue);
    expect(ServiceStatus.isActive(ServiceStatus.completado), isFalse);
    expect(ServiceStatus.isActive(ServiceStatus.cancelado), isFalse);
  });
}

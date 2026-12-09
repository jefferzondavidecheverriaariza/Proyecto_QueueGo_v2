/// Constantes globales de QueueGo. Evita "hard coding" disperso en los widgets.
class AppConstants {
  AppConstants._();

  static const String appName = 'QueueGo';

  /// Deep link registrado en AndroidManifest y en Supabase (Redirect URLs).
  static const String authRedirectUrl = 'queuego://login-callback';

  /// Se agrega a las direcciones escritas para mejorar la geocodificación.
  static const String defaultCitySuffix = 'Valledupar, Cesar, Colombia';

  /// Centro por defecto del mapa y sesgo de las sugerencias (Valledupar).
  static const double defaultLatitude = 10.4631;
  static const double defaultLongitude = -73.2532;

  static const int minPasswordLength = 8;

  /// Velocidad media urbana (km/h) usada SOLO para estimar tiempos en pantalla.
  static const double averageSpeedKmh = 20;
}

/// Roles exactos del sistema (coinciden con profiles.role en PostgreSQL).
class Roles {
  Roles._();

  static const String cliente = 'cliente';
  static const String negocio = 'negocio';
  static const String repartidor = 'repartidor';
  static const String central = 'central';

  static String label(String? role) {
    switch (role) {
      case cliente:
        return 'Cliente';
      case negocio:
        return 'Negocio';
      case repartidor:
        return 'Repartidor';
      case central:
        return 'Central';
      default:
        return 'Usuario';
    }
  }
}

/// Estados del servicio (deben coincidir con service_requests.status).
class ServiceStatus {
  ServiceStatus._();

  static const String pendiente = 'pendiente';
  static const String pagado = 'pagado';
  static const String asignado = 'asignado';
  static const String aceptado = 'aceptado';
  static const String recogido = 'recogido';
  static const String enCamino = 'en_camino';
  static const String enEntrega = 'en_entrega';
  static const String entregado = 'entregado';
  static const String completado = 'completado';
  static const String cancelado = 'cancelado';

  /// Flujo: pendiente -> asignado -> en_camino a recoger -> en_entrega -> completado.
  static const Set<String> active = {
    pendiente,
    pagado,
    asignado,
    aceptado,
    enCamino,
    recogido,
    enEntrega,
  };

  static bool isActive(String status) => active.contains(status);

  static String label(String status) {
    switch (status) {
      case pendiente:
        return 'Buscando repartidor';
      case pagado:
        return 'Buscando repartidor';
      case asignado:
        return 'Repartidor asignado';
      case aceptado:
        return 'Repartidor asignado';
      case enCamino:
        return 'En camino a recoger';
      case recogido:
        return 'En camino a la entrega';
      case enEntrega:
        return 'En camino a la entrega';
      case entregado:
        return 'Entregado';
      case completado:
        return 'Completado';
      case cancelado:
        return 'Cancelado';
      default:
        return status;
    }
  }
}

class PaymentKinds {
  PaymentKinds._();

  static const String efectivo = 'efectivo';
  static const String qr = 'qr';

  static String label(String? kind) {
    switch (kind) {
      case efectivo:
        return 'Efectivo';
      case qr:
        return 'QR';
      default:
        return 'Sin definir';
    }
  }
}

class QrProviders {
  QrProviders._();

  static const List<String> all = ['Nequi', 'Daviplata', 'Bancolombia', 'Otro'];
}

class StorageBuckets {
  StorageBuckets._();

  /// Públicos (imágenes de perfil / logos).
  static const String avatars = 'avatars';
  static const String businessLogos = 'business-logos';

  /// Privados (se leen con URL firmada).
  static const String courierQr = 'courier-qr';
  static const String deliveryEvidence = 'delivery-evidence';
}

class DocumentTypes {
  DocumentTypes._();

  static const List<String> person = ['CC', 'CE', 'TI', 'PA'];
}

/// Estado de aprobación de negocios y repartidores.
class Verification {
  Verification._();

  static const String pendiente = 'pendiente';
  static const String aprobado = 'aprobado';
  static const String rechazado = 'rechazado';

  static String label(String status) {
    switch (status) {
      case aprobado:
        return 'Aprobado';
      case rechazado:
        return 'Rechazado';
      default:
        return 'Pendiente de aprobación';
    }
  }
}

/// Tipos de cuenta que se pueden crear desde el registro público.
class AccountTypes {
  AccountTypes._();

  static const List<String> publicRoles = [Roles.cliente, Roles.negocio];
}

class VehicleTypes {
  VehicleTypes._();

  static const List<String> all = ['Moto', 'Bicicleta', 'Carro', 'Otro'];
}

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../patterns/structural/facade/business_facade.dart';
import '../../patterns/structural/facade/central_facade.dart';
import '../../patterns/structural/facade/courier_facade.dart';
import '../../patterns/structural/facade/queuego_facade.dart';
import '../../repositories/address_repository.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/business_repository.dart';
import '../../repositories/chat_repository.dart';
import '../../repositories/central_repository.dart';
import '../../repositories/courier_repository.dart';
import '../../repositories/notification_repository.dart';
import '../../repositories/payment_method_repository.dart';
import '../../repositories/profile_repository.dart';
import '../../repositories/service_request_repository.dart';
import '../../repositories/storage_repository.dart';
import '../../services/image_service.dart';
import '../../services/location_service.dart';
import '../../services/place_search_service.dart';

/// Inyección de dependencias sencilla: es el ÚNICO lugar donde se eligen las
/// implementaciones concretas (Supabase). Para pruebas se pueden reemplazar
/// las fachadas por otras con repositorios falsos.
///
/// Una fachada por área evita el antipatrón "God Object":
/// - [facade]   : autenticación, perfil, servicios (todos los roles)
/// - [courier]  : repartidor
/// - [business] : negocio
/// - [central]  : administración operativa
class ServiceLocator {
  ServiceLocator._();

  static late QueueGoFacade facade;
  static late CourierFacade courier;
  static late BusinessFacade business;
  static late CentralFacade central;
  static late ChatRepository chat;

  static void init() {
    final client = Supabase.instance.client;

    final auth = SupabaseAuthRepository(client);
    final storage = SupabaseStorageRepository(client);
    final requests = SupabaseServiceRequestRepository(client);
    chat = SupabaseChatRepository(client);
    const location = LocationService();
    final images = ImageService();

    facade = QueueGoFacade(
      auth: auth,
      profiles: SupabaseProfileRepository(client),
      addresses: SupabaseAddressRepository(client),
      payments: SupabasePaymentMethodRepository(client),
      notifications: SupabaseNotificationRepository(client),
      chat: chat,
      storage: storage,
      requests: requests,
      location: location,
      images: images,
      places: PhotonPlaceSearchService(),
    );

    courier = CourierFacade(
      auth: auth,
      courier: SupabaseCourierRepository(client),
      storage: storage,
      images: images,
      location: location,
    );

    business = BusinessFacade(
      auth: auth,
      business: SupabaseBusinessRepository(client),
      requests: requests,
      storage: storage,
      images: images,
    );

    central = CentralFacade(SupabaseCentralRepository(client));
  }
}

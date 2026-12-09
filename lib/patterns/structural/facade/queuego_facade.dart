import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_error.dart';
import '../../../core/utils/geo_utils.dart';
import '../../../core/utils/guard.dart';
import '../../../models/app_notification.dart';
import '../../../models/chat_message.dart';
import '../../../models/chat_thread.dart';
import '../../../models/customer_address.dart';
import '../../../models/delivery_service.dart';
import '../../../models/payment_method.dart';
import '../../../models/place_suggestion.dart';
import '../../../models/profile.dart';
import '../../../models/tracking_info.dart';
import '../../../models/service_request.dart';
import '../../../repositories/address_repository.dart';
import '../../../repositories/auth_repository.dart';
import '../../../repositories/chat_repository.dart';
import '../../../repositories/notification_repository.dart';
import '../../../repositories/payment_method_repository.dart';
import '../../../repositories/profile_repository.dart';
import '../../../repositories/service_request_repository.dart';
import '../../../repositories/storage_repository.dart';
import '../../../services/image_service.dart';
import '../../../services/location_service.dart';
import '../../../services/place_search_service.dart';
import '../../behavioral/strategy/pricing_strategy.dart';

/// Resultado de enviar una solicitud de servicio.
class SubmittedRequest {
  final String requestId;
  final double price;

  /// false = la solicitud quedó registrada pero aún no hay repartidor disponible.
  final bool courierAssigned;

  const SubmittedRequest({
    required this.requestId,
    required this.price,
    required this.courierAssigned,
  });
}

/// Cotización mostrada antes de confirmar.
class QuotePreview {
  final double distanceKm;
  final int estimatedMinutes;
  final PriceQuote quote;

  const QuotePreview({
    required this.distanceKm,
    required this.estimatedMinutes,
    required this.quote,
  });
}

/// FACADE: punto único de entrada para la interfaz.
/// Flutter -> QueueGoFacade -> repositorios (Auth, Perfil, Storage, Servicios...).
/// Las pantallas NO conocen Supabase ni sus tablas.
class QueueGoFacade {
  final AuthRepository _auth;
  final ProfileRepository _profiles;
  final AddressRepository _addresses;
  final PaymentMethodRepository _payments;
  final NotificationRepository _notifications;
  final ChatRepository _chat;
  final StorageRepository _storage;
  final ServiceRequestRepository _requests;
  final LocationService _location;
  final ImageService _images;
  final PlaceSearchService _places;

  QueueGoFacade({
    required AuthRepository auth,
    required ProfileRepository profiles,
    required AddressRepository addresses,
    required PaymentMethodRepository payments,
    required NotificationRepository notifications,
    required ChatRepository chat,
    required StorageRepository storage,
    required ServiceRequestRepository requests,
    required LocationService location,
    required ImageService images,
    required PlaceSearchService places,
  }) : _auth = auth,
       _profiles = profiles,
       _addresses = addresses,
       _payments = payments,
       _notifications = notifications,
       _chat = chat,
       _storage = storage,
       _requests = requests,
       _location = location,
       _images = images,
       _places = places;

  /// Ejecuta una operación y traduce cualquier error a un mensaje amigable.
  Future<T> _guard<T>(Future<T> Function() action) => guarded(action);

  String get _userId {
    final id = _auth.currentUserId;
    if (id == null) {
      throw const AppException('Tu sesión expiró. Inicia sesión de nuevo.');
    }
    return id;
  }

  // ---------------------------------------------------------------- Auth

  Stream<AuthStatus> get authChanges => _auth.authChanges;
  bool get isSignedIn => _auth.currentUserId != null;
  String? get currentUserId => _auth.currentUserId;
  String? get currentEmail => _auth.currentEmail;
  DateTime? get lastSignInAt => _auth.lastSignInAt;

  Future<void> signIn(String email, String password) {
    return _guard(() => _auth.signIn(email: email, password: password));
  }

  /// Registro público de clientes y negocios; repartidores solo por invitación.
  /// Los negocios quedan pendientes hasta que Central los apruebe.
  /// Devuelve true si la sesión quedó iniciada (false = debe confirmar el correo).
  Future<bool> register({
    required String role,
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
    required String email,
    required String password,
    Map<String, String> extra = const {},
  }) {
    return _guard(() async {
      if (!AccountTypes.publicRoles.contains(role)) {
        throw const AppException('Tipo de cuenta no permitido.');
      }

      final signedIn = await _auth.signUp(
        email: email,
        password: password,
        metadata: {
          'full_name': fullName.trim(),
          'document_type': documentType,
          'document_number': documentNumber.trim(),
          'phone': phone.trim(),
          'role': role,
          ...extra,
        },
      );

      if (signedIn) {
        // Garantiza que el perfil quede completo aunque el trigger de la BD
        // solo copie algunos campos de los metadatos.
        try {
          await _profiles.update(
            _userId,
            fullName: fullName,
            documentType: documentType,
            documentNumber: documentNumber,
            phone: phone,
          );
        } catch (_) {
          // No bloquea el registro; el usuario puede completar "Mis datos".
        }
      }

      return signedIn;
    });
  }

  Future<void> signInWithGoogle() => _guard(_auth.signInWithGoogle);

  Future<void> sendPasswordReset(String email) {
    return _guard(() => _auth.sendPasswordReset(email));
  }

  Future<void> updatePassword(String newPassword) {
    return _guard(() => _auth.updatePassword(newPassword));
  }

  /// Cambio de contraseña verificando primero la contraseña actual.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _guard(() async {
      final email = _auth.currentEmail;
      if (email == null) {
        throw const AppException('Tu sesión expiró. Inicia sesión de nuevo.');
      }

      try {
        await _auth.signIn(email: email, password: currentPassword);
      } catch (_) {
        throw const AppException('La contraseña actual no es correcta.');
      }

      await _auth.updatePassword(newPassword);
    });
  }

  Future<void> signOut({bool allDevices = false}) {
    return _guard(() => _auth.signOut(allDevices: allDevices));
  }

  // -------------------------------------------------------------- Perfil

  Future<Profile?> currentProfile() {
    return _guard(() => _profiles.fetch(_userId));
  }

  Future<void> updateProfile({
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) {
    return _guard(
      () => _profiles.update(
        _userId,
        fullName: fullName,
        documentType: documentType,
        documentNumber: documentNumber,
        phone: phone,
      ),
    );
  }

  /// Sube la foto a Storage y actualiza profiles.avatar_url. Devuelve la URL.
  Future<String> changeAvatar(Uint8List bytes, String contentType) {
    return _guard(() async {
      final extension = contentType == 'image/png' ? 'png' : 'jpg';
      final path = '$_userId/avatar.$extension';

      await _storage.uploadImage(
        bucket: StorageBuckets.avatars,
        path: path,
        bytes: bytes,
        contentType: contentType,
      );

      // El parámetro evita que se muestre la imagen anterior en caché.
      final url =
          '${_storage.publicUrl(StorageBuckets.avatars, path)}?v=${DateTime.now().millisecondsSinceEpoch}';

      await _profiles.setAvatarUrl(_userId, url);
      return url;
    });
  }

  // ------------------------------------------------- Fotos y ubicación

  Future<PickedImage?> pickImage({required bool fromCamera}) {
    return _images.pick(fromCamera: fromCamera);
  }

  Future<GeoPoint> currentLocation() => _location.currentPosition();

  Future<GeoPoint> geocode(String address) => _location.geocode(address);

  Future<String?> addressFor(GeoPoint point) => _location.addressFor(point);

  /// Sugerencias de direcciones mientras el usuario escribe.
  Future<List<PlaceSuggestion>> searchPlaces(String query, {GeoPoint? near}) {
    return _guard(
      () => _places.search(
        query,
        nearLatitude: near?.latitude ?? AppConstants.defaultLatitude,
        nearLongitude: near?.longitude ?? AppConstants.defaultLongitude,
      ),
    );
  }

  /// Dirección en TEXTO de unas coordenadas (nunca devuelve coordenadas).
  Future<String> describeLocation(GeoPoint point) async {
    final fromDevice = await _location.addressFor(point);
    if (fromDevice != null && fromDevice.trim().isNotEmpty) return fromDevice;

    final fromSearch = await _places.reverse(point.latitude, point.longitude);
    if (fromSearch != null && fromSearch.trim().isNotEmpty) return fromSearch;

    return 'Ubicación seleccionada';
  }

  // ---------------------------------------------------------- Direcciones

  Future<List<CustomerAddress>> addresses() {
    return _guard(() => _addresses.list(_userId));
  }

  /// Crea o edita una dirección (ubica las coordenadas automáticamente).
  Future<void> saveAddress({
    String? id,
    required String label,
    required String address,
    required bool makeDefault,
    GeoPoint? point,
  }) {
    return _guard(() async {
      // Si el usuario ya eligió una sugerencia o un punto en el mapa se usa
      // esa ubicación; si solo escribió texto, se ubica automáticamente.
      final located = point ?? await _location.geocode(address);

      if (id == null) {
        await _addresses.create(
          userId: _userId,
          label: label,
          address: address,
          latitude: located.latitude,
          longitude: located.longitude,
          makeDefault: makeDefault,
        );
      } else {
        await _addresses.update(
          id: id,
          label: label,
          address: address,
          latitude: located.latitude,
          longitude: located.longitude,
        );
        if (makeDefault) await _addresses.setDefault(_userId, id);
      }
    });
  }

  Future<void> deleteAddress(String id) {
    return _guard(() => _addresses.delete(id));
  }

  Future<void> setDefaultAddress(String id) {
    return _guard(() => _addresses.setDefault(_userId, id));
  }

  // ------------------------------------------------------ Métodos de pago

  Future<List<PaymentMethod>> paymentMethods() {
    return _guard(() => _payments.list(_userId));
  }

  Future<void> savePaymentMethod({
    String? id,
    required String kind,
    required String label,
    String? provider,
    required bool makeDefault,
  }) {
    return _guard(() async {
      final cleanProvider = kind == PaymentKinds.qr ? provider : null;

      if (id == null) {
        await _payments.create(
          userId: _userId,
          kind: kind,
          label: label,
          provider: cleanProvider,
          makeDefault: makeDefault,
        );
      } else {
        await _payments.update(
          id: id,
          kind: kind,
          label: label,
          provider: cleanProvider,
        );
        if (makeDefault) await _payments.setDefault(_userId, id);
      }
    });
  }

  Future<void> deletePaymentMethod(String id) {
    return _guard(() => _payments.delete(id));
  }

  Future<void> setDefaultPaymentMethod(String id) {
    return _guard(() => _payments.setDefault(_userId, id));
  }

  // -------------------------------------------------------- Notificaciones

  Future<List<AppNotification>> notifications() {
    return _guard(() => _notifications.list(_userId));
  }

  Future<int> unreadNotificationCount() {
    return _guard(() => _notifications.unreadCount(_userId));
  }

  Future<void> markNotificationRead(String id) {
    return _guard(() => _notifications.markRead(id));
  }

  Future<void> markAllNotificationsRead() {
    return _guard(() => _notifications.markAllRead(_userId));
  }

  // ---------------------------------------------------------------- Chat

  Future<String> openServiceChat(String requestId) {
    return _guard(() => _chat.openServiceThread(requestId));
  }

  Future<String> openCentralChat() {
    return _guard(_chat.openCentralThread);
  }

  Future<String> openCourierChat(String courierId) {
    return _guard(() => _chat.openCourierThread(courierId));
  }

  Future<List<ChatThread>> centralChatInbox() {
    return _guard(_chat.centralInbox);
  }

  Future<List<ChatMessage>> chatMessages(String threadId) {
    return _guard(() => _chat.messages(threadId));
  }

  Stream<List<ChatMessage>> watchChatMessages(String threadId) {
    return _chat.watchMessages(threadId);
  }

  Future<void> sendChatMessage(String threadId, String body) {
    return _guard(() => _chat.sendMessage(threadId, body));
  }

  Future<void> markChatRead(String threadId) {
    return _guard(() => _chat.markRead(threadId));
  }

  Future<int> unreadChatCount() {
    return _guard(_chat.unreadCount);
  }

  // ------------------------------------------------------------- Servicios

  /// Catálogo visible para los usuarios ("Otros servicios" se oculta).
  Future<List<DeliveryService>> catalog() {
    return _guard(() async {
      final all = await _requests.services();
      return all.where((s) => !s.isHiddenForUsers).toList();
    });
  }

  /// Vista previa de precio (Strategy). El precio final lo fija el servidor.
  QuotePreview quote({
    required DeliveryService service,
    required GeoPoint pickup,
    required GeoPoint delivery,
  }) {
    final distance = GeoUtils.distanceKm(
      pickup.latitude,
      pickup.longitude,
      delivery.latitude,
      delivery.longitude,
    );

    final minutes = (distance / AppConstants.averageSpeedKmh * 60).ceil();

    final quote = PricingStrategySelector.forService(service).calculate(
      service: service,
      distanceKm: distance,
      estimatedMinutes: minutes,
    );

    return QuotePreview(
      distanceKm: distance,
      estimatedMinutes: minutes,
      quote: quote,
    );
  }

  /// Crea la solicitud, registra el método de pago y lanza la asignación
  /// automática del repartidor (nunca se elige manualmente).
  Future<SubmittedRequest> submitServiceRequest({
    required String requesterType,
    required DeliveryService service,
    required String pickupAddress,
    required String pickupContactName,
    required GeoPoint pickup,
    required String deliveryAddress,
    String? deliveryContactName,
    required GeoPoint delivery,
    required String paymentKind,
    String? notes,
  }) {
    return _guard(() async {
      final created = await _requests.create(
        requesterType: requesterType,
        deliveryServiceId: service.id,
        pickupAddress: pickupAddress.trim(),
        pickupContactName: pickupContactName.trim(),
        pickupLatitude: pickup.latitude,
        pickupLongitude: pickup.longitude,
        deliveryAddress: deliveryAddress.trim(),
        deliveryContactName:
            (deliveryContactName == null || deliveryContactName.trim().isEmpty)
            ? null
            : deliveryContactName.trim(),
        deliveryLatitude: delivery.latitude,
        deliveryLongitude: delivery.longitude,
        notes: (notes == null || notes.trim().isEmpty) ? null : notes.trim(),
      );

      final requestId = created['id'] as String?;
      if (requestId == null) {
        throw const AppException(ErrorMapper.generic);
      }

      final price = (created['service_price'] as num?)?.toDouble() ?? 0;

      await _requests.registerPayment(
        requestId: requestId,
        paymentMethod: paymentKind,
      );

      var assigned = true;
      try {
        await _requests.autoAssign(requestId);
      } catch (_) {
        // Sin repartidor elegible por ahora: la solicitud queda en espera.
        assigned = false;
      }

      return SubmittedRequest(
        requestId: requestId,
        price: price,
        courierAssigned: assigned,
      );
    });
  }

  Future<List<ServiceRequest>> myRequests() {
    return _guard(_requests.mine);
  }

  Future<List<ServiceRequest>> myRequestsInRange({
    required DateTime start,
    required DateTime endExclusive,
  }) {
    return _guard(
      () => _requests.mineInRange(start: start, endExclusive: endExclusive),
    );
  }

  /// Reintenta la asignación automática de un servicio que sigue esperando
  /// repartidor. No falla si todavía no hay ninguno disponible.
  Future<bool> retryAssignment(String requestId) async {
    try {
      await _requests.autoAssign(requestId);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Estado actual de un servicio (para el Observer).
  Future<String?> requestStatus(String requestId) async {
    final row = await _requests.findById(requestId);
    return row?['status'] as String?;
  }

  // --------------------------------------------- Aprobación de cuentas

  /// Para negocios y repartidores: crea el perfil de rol si falta y devuelve
  /// su estado de aprobación. Para los demás roles devuelve "aprobado".
  Future<String> roleVerificationStatus() {
    return _guard(_profiles.ensureRoleProfile);
  }

  // ------------------------------------------------------- Seguimiento

  Future<TrackingInfo> trackingInfo(String requestId) {
    return _guard(() => _requests.trackingInfo(requestId));
  }

  Future<void> rateCourier({
    required String requestId,
    required int stars,
    required bool wasFast,
    required bool wasCareful,
  }) {
    return _guard(
      () => _requests.rateCourier(
        requestId: requestId,
        stars: stars,
        wasFast: wasFast,
        wasCareful: wasCareful,
      ),
    );
  }

  Future<Map<String, dynamic>?> requestById(String requestId) {
    return _guard(() => _requests.findById(requestId));
  }

  Future<void> cancelService(String requestId) {
    return _guard(() => _requests.cancel(requestId));
  }

  Future<void> reportIncident(String requestId, String description) {
    return _guard(() => _requests.reportIncident(requestId, description));
  }

  /// URL temporal para ver un archivo privado (QR del repartidor).
  Future<String> privateImageUrl(String bucket, String path) {
    return _guard(() => _storage.signedUrl(bucket, path));
  }
}

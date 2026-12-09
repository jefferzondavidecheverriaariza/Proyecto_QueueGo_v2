import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_error.dart';
import '../../../core/utils/guard.dart';
import '../../../models/courier_dashboard.dart';
import '../../../models/central_company_settings.dart';
import '../../../models/courier_service.dart';
import '../../../repositories/auth_repository.dart';
import '../../../repositories/courier_repository.dart';
import '../../../repositories/storage_repository.dart';
import '../../../services/courier_location_reporter.dart';
import '../../../services/image_service.dart';
import '../../../services/location_service.dart';

/// FACADE del repartidor: simplifica ubicación, evidencias, QR y servicios.
class CourierFacade {
  final AuthRepository _auth;
  final CourierRepository _courier;
  final StorageRepository _storage;
  final ImageService _images;
  final LocationService _location;
  final CourierLocationReporter reporter;

  CourierFacade({
    required AuthRepository auth,
    required CourierRepository courier,
    required StorageRepository storage,
    required ImageService images,
    required LocationService location,
  }) : _auth = auth,
       _courier = courier,
       _storage = storage,
       _images = images,
       _location = location,
       reporter = CourierLocationReporter(location, courier);

  String get _userId {
    final id = _auth.currentUserId;
    if (id == null) {
      throw const AppException('Tu sesión expiró. Inicia sesión de nuevo.');
    }
    return id;
  }

  Future<CourierDashboardData> dashboard() => guarded(_courier.dashboard);

  /// Al activarse se pide el GPS y comienza a reportar la ubicación.
  Future<void> setAvailability(bool available) {
    return guarded(() async {
      if (available) {
        // Falla con un mensaje claro si no hay permiso o el GPS está apagado.
        await _location.currentPosition();
      }

      await _courier.setAvailability(available);

      if (available) {
        await reporter.start();
      } else {
        reporter.stop();
      }
    });
  }

  Future<void> reportPassPayment(String reference) {
    return guarded(() => _courier.reportPassPayment(reference.trim()));
  }

  Future<List<CourierService>> myServices({required bool history}) {
    return guarded(() => _courier.myServices(history: history));
  }

  Future<CourierCertificateData> certificateData() {
    return guarded(_courier.certificateData);
  }

  Future<void> acceptService(String requestId) {
    return guarded(() => _courier.acceptService(requestId));
  }

  Future<void> advanceService(String requestId, String nextStatus) {
    return guarded(() => _courier.advanceService(requestId, nextStatus));
  }

  /// Valida el código con el servidor, sube la foto de evidencia y completa el servicio.
  Future<void> confirmDelivery({
    required String requestId,
    required String code,
    required Uint8List photo,
    required String photoContentType,
    required bool paymentReceived,
  }) {
    return guarded(() async {
      final extension = photoContentType == 'image/png' ? 'png' : 'jpg';
      final path = '$_userId/$requestId.$extension';

      await _storage.uploadImage(
        bucket: StorageBuckets.deliveryEvidence,
        path: path,
        bytes: photo,
        contentType: photoContentType,
      );

      await _courier.confirmDelivery(
        requestId: requestId,
        code: code.trim(),
        photoPath: path,
        paymentReceived: paymentReceived,
      );
    });
  }

  /// La evidencia solo se puede tomar con la cámara (pide permiso al usarla).
  Future<PickedImage?> takeEvidencePhoto() => _images.pick(fromCamera: true);

  Future<PickedImage?> pickQrImage({required bool fromCamera}) {
    return _images.pick(fromCamera: fromCamera);
  }

  Future<void> updateVehicle({
    required String vehicleType,
    required String vehiclePlate,
  }) {
    return guarded(
      () => _courier.updateVehicle(
        vehicleType: vehicleType,
        vehiclePlate: vehiclePlate.trim().toUpperCase(),
      ),
    );
  }

  Future<void> saveQr({
    required Uint8List? image,
    required String contentType,
    required String provider,
    required String reference,
    required String? currentPath,
  }) {
    return guarded(() async {
      var path = currentPath;

      if (image != null) {
        final extension = contentType == 'image/png' ? 'png' : 'jpg';
        path = '$_userId/qr.$extension';

        await _storage.uploadImage(
          bucket: StorageBuckets.courierQr,
          path: path,
          bytes: image,
          contentType: contentType,
        );
      }

      if (path == null) {
        throw const AppException('Agrega la imagen de tu código QR.');
      }

      await _courier.setQr(
        path: path,
        provider: provider,
        reference: reference.trim(),
      );
    });
  }

  /// URL temporal para ver un archivo privado (QR propio).
  Future<String> privateImageUrl(String bucket, String path) {
    return guarded(() => _storage.signedUrl(bucket, path));
  }

  Future<GeoPoint> currentLocation() => _location.currentPosition();

  void dispose() => reporter.stop();
}

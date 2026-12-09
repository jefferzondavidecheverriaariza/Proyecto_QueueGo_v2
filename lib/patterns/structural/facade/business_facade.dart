import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/app_error.dart';
import '../../../core/utils/guard.dart';
import '../../../models/business_profile.dart';
import '../../../models/service_request.dart';
import '../../../repositories/auth_repository.dart';
import '../../../repositories/business_repository.dart';
import '../../../repositories/service_request_repository.dart';
import '../../../repositories/storage_repository.dart';
import '../../../services/image_service.dart';

/// Punto del reporte mensual del negocio.
class MonthlyPoint {
  final DateTime month;
  final int services;
  final double spend;

  const MonthlyPoint({
    required this.month,
    required this.services,
    required this.spend,
  });
}

class BusinessReport {
  final List<ServiceRequest> requests;
  final List<MonthlyPoint> months;
  final Map<String, int> byType;
  final int total;
  final int completed;
  final int cancelled;
  final int active;
  final double monthSpend;
  final double totalSpend;

  const BusinessReport({
    required this.requests,
    required this.months,
    required this.byType,
    required this.total,
    required this.completed,
    required this.cancelled,
    required this.active,
    required this.monthSpend,
    required this.totalSpend,
  });
}

/// FACADE del negocio: datos del negocio, logo y reportes.
class BusinessFacade {
  final AuthRepository _auth;
  final BusinessRepository _business;
  final ServiceRequestRepository _requests;
  final StorageRepository _storage;
  final ImageService _images;

  BusinessFacade({
    required AuthRepository auth,
    required BusinessRepository business,
    required ServiceRequestRepository requests,
    required StorageRepository storage,
    required ImageService images,
  }) : _auth = auth,
       _business = business,
       _requests = requests,
       _storage = storage,
       _images = images;

  Future<BusinessProfile?> mine() => guarded(_business.mine);

  Future<void> update({
    required String legalName,
    required String commercialName,
    required String nit,
    required String address,
    required String description,
  }) {
    return guarded(
      () => _business.update(
        legalName: legalName,
        commercialName: commercialName,
        nit: nit,
        address: address,
        description: description,
      ),
    );
  }

  Future<PickedImage?> pickLogo({required bool fromCamera}) {
    return _images.pick(fromCamera: fromCamera);
  }

  Future<String> changeLogo(Uint8List bytes, String contentType) {
    return guarded(() async {
      final userId = _auth.currentUserId;
      if (userId == null) {
        throw const AppException('Tu sesión expiró. Inicia sesión de nuevo.');
      }

      final extension = contentType == 'image/png' ? 'png' : 'jpg';
      final path = '$userId/logo.$extension';

      await _storage.uploadImage(
        bucket: StorageBuckets.businessLogos,
        path: path,
        bytes: bytes,
        contentType: contentType,
      );

      final url =
          '${_storage.publicUrl(StorageBuckets.businessLogos, path)}?v=${DateTime.now().millisecondsSinceEpoch}';

      await _business.setLogo(url);
      return url;
    });
  }

  /// Estadísticas del negocio calculadas con sus propios servicios (RLS).
  Future<BusinessReport> report() {
    return guarded(() async {
      final requests = await _requests.mine();
      return buildReport(requests, DateTime.now());
    });
  }

  Future<List<ServiceRequest>> reportRequests({
    required DateTime start,
    required DateTime endExclusive,
  }) {
    return guarded(
      () => _requests.mineInRange(start: start, endExclusive: endExclusive),
    );
  }

  static BusinessReport buildReport(
    List<ServiceRequest> requests,
    DateTime now,
  ) {
    final months = <MonthlyPoint>[];

    for (var i = 5; i >= 0; i--) {
      final month = DateTime(now.year, now.month - i, 1);
      final inMonth = requests.where((r) {
        final d = r.createdAt.toLocal();
        return d.year == month.year && d.month == month.month;
      }).toList();

      months.add(
        MonthlyPoint(
          month: month,
          services: inMonth.length,
          spend: inMonth
              .where((r) => !r.isCancelled)
              .fold<double>(0, (sum, r) => sum + r.servicePrice),
        ),
      );
    }

    final byType = <String, int>{};
    for (final r in requests) {
      final name = r.serviceName ?? 'Servicio';
      byType[name] = (byType[name] ?? 0) + 1;
    }

    return BusinessReport(
      requests: List.unmodifiable(requests),
      months: months,
      byType: byType,
      total: requests.length,
      completed: requests.where((r) => r.isCompleted).length,
      cancelled: requests.where((r) => r.isCancelled).length,
      active: requests.where((r) => r.isActive).length,
      monthSpend: months.last.spend,
      totalSpend: requests
          .where((r) => !r.isCancelled)
          .fold<double>(0, (sum, r) => sum + r.servicePrice),
    );
  }
}

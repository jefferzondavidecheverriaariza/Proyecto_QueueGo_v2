import '../../../core/utils/guard.dart';
import '../../../models/admin_models.dart';
import '../../../models/central_company_settings.dart';
import '../../../models/delivery_service.dart';
import '../../../repositories/central_repository.dart';

/// FACADE de Central: supervisión de la operación (sin asignar manualmente).
class CentralFacade {
  final CentralRepository _central;

  CentralFacade(this._central);

  Future<AdminStats> stats() => guarded(_central.stats);

  Future<List<AdminUser>> users(String role) {
    return guarded(() => _central.users(role));
  }

  Future<void> inviteCourier({
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
    required String email,
    required String vehicleType,
    required String vehiclePlate,
  }) {
    return guarded(
      () => _central.inviteCourier(
        fullName: fullName,
        documentType: documentType,
        documentNumber: documentNumber,
        phone: phone,
        email: email,
        vehicleType: vehicleType,
        vehiclePlate: vehiclePlate,
      ),
    );
  }

  Future<void> setUserActive(String userId, bool active) {
    return guarded(() => _central.setUserActive(userId, active));
  }

  Future<void> setVerification({
    required String role,
    required String roleProfileId,
    required String status,
  }) {
    return guarded(
      () => _central.setVerification(
        role: role,
        roleProfileId: roleProfileId,
        status: status,
      ),
    );
  }

  Future<List<AdminService>> services({String? status, int limit = 100}) {
    return guarded(() => _central.services(status: status, limit: limit));
  }

  Future<List<AdminService>> reportServices({
    required DateTime start,
    required DateTime endExclusive,
  }) {
    return guarded(
      () => _central.reportServices(start: start, endExclusive: endExclusive),
    );
  }

  Future<List<AdminCourier>> couriers() => guarded(_central.couriers);

  Future<void> confirmCourierPass(String passId) {
    return guarded(() => _central.confirmCourierPass(passId));
  }

  Future<double> dailyPassAmount() => guarded(_central.dailyPassAmount);

  Future<void> setDailyPassAmount(double amount) {
    return guarded(() => _central.setDailyPassAmount(amount));
  }

  Future<List<DeliveryService>> deliveryServices() {
    return guarded(_central.deliveryServices);
  }

  Future<CentralCompanySettings> companySettings() {
    return guarded(_central.companySettings);
  }

  Future<void> updateCompanySettings(CentralCompanySettings settings) {
    return guarded(() => _central.updateCompanySettings(settings));
  }

  Future<void> updateDeliveryService({
    required String id,
    required String name,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  }) {
    return guarded(
      () => _central.updateDeliveryService(
        id: id,
        name: name,
        basePrice: basePrice,
        pricePerKm: pricePerKm,
        includedMinutes: includedMinutes,
        extraIntervalMinutes: extraIntervalMinutes,
        extraIntervalPrice: extraIntervalPrice,
        isActive: isActive,
      ),
    );
  }

  Future<void> createDeliveryService({
    required String name,
    required String description,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  }) {
    return guarded(
      () => _central.createDeliveryService(
        name: name,
        description: description,
        basePrice: basePrice,
        pricePerKm: pricePerKm,
        includedMinutes: includedMinutes,
        extraIntervalMinutes: extraIntervalMinutes,
        extraIntervalPrice: extraIntervalPrice,
        isActive: isActive,
      ),
    );
  }

  Future<List<Incident>> incidents() => guarded(_central.incidents);

  Future<void> resolveIncident(String id) {
    return guarded(() => _central.resolveIncident(id));
  }

  /// Reintenta la asignación AUTOMÁTICA de servicios en espera (no elige repartidor).
  Future<int> runAutoAssignment() => guarded(_central.runAutoAssignment);
}

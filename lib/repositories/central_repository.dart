import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/app_error.dart';
import '../core/utils/json_utils.dart';
import '../models/admin_models.dart';
import '../models/central_company_settings.dart';
import '../models/delivery_service.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

/// Operaciones de supervisión de Central (todas validan is_central() en la BD).
abstract class CentralRepository {
  Future<AdminStats> stats();
  Future<List<AdminUser>> users(String role);
  Future<void> inviteCourier({
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
    required String email,
    required String vehicleType,
    required String vehiclePlate,
  });
  Future<void> setUserActive(String userId, bool active);

  Future<void> setVerification({
    required String role,
    required String roleProfileId,
    required String status,
  });

  Future<List<AdminService>> services({String? status, int limit = 100});
  Future<List<AdminService>> reportServices({
    required DateTime start,
    required DateTime endExclusive,
  });
  Future<List<AdminCourier>> couriers();
  Future<void> confirmCourierPass(String passId);

  Future<double> dailyPassAmount();
  Future<void> setDailyPassAmount(double amount);

  Future<List<DeliveryService>> deliveryServices();
  Future<CentralCompanySettings> companySettings();
  Future<void> updateCompanySettings(CentralCompanySettings settings);

  Future<void> updateDeliveryService({
    required String id,
    required String name,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  });
  Future<void> createDeliveryService({
    required String name,
    required String description,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  });

  Future<List<Incident>> incidents();
  Future<void> resolveIncident(String id);

  /// Reintenta la asignación automática de los servicios en espera.
  Future<int> runAutoAssignment();
}

class SupabaseCentralRepository implements CentralRepository {
  final SupabaseClient _client;
  final AdminStatsAdapter _statsAdapter;
  final AdminUserAdapter _userAdapter;
  final AdminServiceAdapter _serviceAdapter;
  final AdminCourierAdapter _courierAdapter;
  final DeliveryServiceAdapter _deliveryAdapter;
  final IncidentAdapter _incidentAdapter;

  SupabaseCentralRepository(
    this._client, {
    AdminStatsAdapter statsAdapter = const AdminStatsAdapter(),
    AdminUserAdapter userAdapter = const AdminUserAdapter(),
    AdminServiceAdapter serviceAdapter = const AdminServiceAdapter(),
    AdminCourierAdapter courierAdapter = const AdminCourierAdapter(),
    DeliveryServiceAdapter deliveryAdapter = const DeliveryServiceAdapter(),
    IncidentAdapter incidentAdapter = const IncidentAdapter(),
  }) : _statsAdapter = statsAdapter,
       _userAdapter = userAdapter,
       _serviceAdapter = serviceAdapter,
       _courierAdapter = courierAdapter,
       _deliveryAdapter = deliveryAdapter,
       _incidentAdapter = incidentAdapter;

  @override
  Future<AdminStats> stats() async {
    final result = await _client.rpc('central_dashboard_stats');
    return _statsAdapter.fromMap(JsonUtils.asMap(result));
  }

  @override
  Future<List<AdminUser>> users(String role) async {
    final result = await _client.rpc(
      'central_list_users',
      params: {'p_role': role},
    );
    return _userAdapter.fromList(result);
  }

  @override
  Future<void> inviteCourier({
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
    required String email,
    required String vehicleType,
    required String vehiclePlate,
  }) async {
    try {
      await _client.functions.invoke(
        'invite-courier',
        body: {
          'full_name': fullName.trim(),
          'document_type': documentType,
          'document_number': documentNumber.trim(),
          'phone': phone.trim(),
          'email': email.trim(),
          'vehicle_type': vehicleType,
          'vehicle_plate': vehiclePlate.trim().toUpperCase(),
        },
      );
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] is String) {
        throw AppException(details['error'] as String);
      }
      rethrow;
    }
  }

  @override
  Future<void> setUserActive(String userId, bool active) async {
    await _client.rpc(
      'central_set_user_active',
      params: {'p_user_id': userId, 'p_active': active},
    );
  }

  @override
  Future<void> setVerification({
    required String role,
    required String roleProfileId,
    required String status,
  }) async {
    await _client.rpc(
      'central_set_verification',
      params: {
        'p_role': role,
        'p_profile_id': roleProfileId,
        'p_status': status,
      },
    );
  }

  @override
  Future<List<AdminService>> services({String? status, int limit = 100}) async {
    final result = await _client.rpc(
      'central_list_services',
      params: {'p_status': status, 'p_limit': limit},
    );
    return _serviceAdapter.fromList(result);
  }

  @override
  Future<List<AdminService>> reportServices({
    required DateTime start,
    required DateTime endExclusive,
  }) async {
    final result = await _client.rpc(
      'central_report_services',
      params: {
        'p_start': start.toUtc().toIso8601String(),
        'p_end_exclusive': endExclusive.toUtc().toIso8601String(),
      },
    );
    return _serviceAdapter.fromList(result);
  }

  @override
  Future<List<AdminCourier>> couriers() async {
    final result = await _client.rpc('central_list_couriers');
    return _courierAdapter.fromList(result);
  }

  @override
  Future<void> confirmCourierPass(String passId) async {
    await _client.rpc(
      'central_confirm_courier_pass',
      params: {'p_pass_id': passId},
    );
  }

  @override
  Future<double> dailyPassAmount() async {
    final result = await _client.rpc('central_get_settings');
    return JsonUtils.number(JsonUtils.asMap(result)['daily_pass_amount']);
  }

  @override
  Future<void> setDailyPassAmount(double amount) async {
    await _client.rpc(
      'central_set_daily_pass_amount',
      params: {'p_amount': amount},
    );
  }

  @override
  Future<List<DeliveryService>> deliveryServices() async {
    final result = await _client.rpc('central_list_delivery_services');
    return _deliveryAdapter.fromList(result);
  }

  @override
  Future<CentralCompanySettings> companySettings() async {
    final result = await _client.rpc('central_get_company_settings');
    return CentralCompanySettings.fromMap(JsonUtils.asMap(result));
  }

  @override
  Future<void> updateCompanySettings(CentralCompanySettings settings) async {
    await _client.rpc(
      'central_set_company_settings',
      params: settings.toRpcParams(),
    );
  }

  @override
  Future<void> updateDeliveryService({
    required String id,
    required String name,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  }) async {
    await _client.rpc(
      'central_update_delivery_service',
      params: {
        'p_id': id,
        'p_name': name,
        'p_base_price': basePrice,
        'p_price_per_km': pricePerKm,
        'p_included_minutes': includedMinutes,
        'p_extra_interval_minutes': extraIntervalMinutes,
        'p_extra_interval_price': extraIntervalPrice,
        'p_is_active': isActive,
      },
    );
  }

  @override
  Future<void> createDeliveryService({
    required String name,
    required String description,
    required double basePrice,
    required double pricePerKm,
    required int includedMinutes,
    required int extraIntervalMinutes,
    required double extraIntervalPrice,
    required bool isActive,
  }) async {
    await _client.rpc(
      'central_create_delivery_service',
      params: {
        'p_name': name,
        'p_description': description,
        'p_base_price': basePrice,
        'p_price_per_km': pricePerKm,
        'p_included_minutes': includedMinutes,
        'p_extra_interval_minutes': extraIntervalMinutes,
        'p_extra_interval_price': extraIntervalPrice,
        'p_is_active': isActive,
      },
    );
  }

  @override
  Future<List<Incident>> incidents() async {
    final result = await _client.rpc('central_list_incidents');
    return _incidentAdapter.fromList(result);
  }

  @override
  Future<void> resolveIncident(String id) async {
    await _client.rpc(
      'central_resolve_incident',
      params: {'p_incident_id': id},
    );
  }

  @override
  Future<int> runAutoAssignment() async {
    final result = await _client.rpc('central_run_auto_assignment');
    return JsonUtils.integer(JsonUtils.asMap(result)['assigned']);
  }
}

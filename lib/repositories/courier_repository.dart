import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/app_error.dart';
import '../core/utils/json_utils.dart';
import '../models/courier_dashboard.dart';
import '../models/central_company_settings.dart';
import '../models/courier_service.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

/// Operaciones del repartidor. Toda la autorización se valida en la base de
/// datos (funciones SECURITY DEFINER), no solo en la app.
abstract class CourierRepository {
  Future<CourierDashboardData> dashboard();
  Future<void> setAvailability(bool available);
  Future<void> reportPassPayment(String reference);

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? heading,
    double? speed,
  });

  Future<List<CourierService>> myServices({required bool history});
  Future<CourierCertificateData> certificateData();
  Future<void> acceptService(String requestId);
  Future<void> advanceService(String requestId, String nextStatus);

  Future<void> confirmDelivery({
    required String requestId,
    required String code,
    required String photoPath,
    required bool paymentReceived,
  });

  Future<void> updateVehicle({
    required String vehicleType,
    required String vehiclePlate,
  });

  Future<void> setQr({
    required String path,
    required String provider,
    required String reference,
  });
}

class SupabaseCourierRepository implements CourierRepository {
  final SupabaseClient _client;
  final CourierDashboardAdapter _dashboardAdapter;
  final CourierServiceAdapter _serviceAdapter;

  SupabaseCourierRepository(
    this._client, {
    CourierDashboardAdapter dashboardAdapter = const CourierDashboardAdapter(),
    CourierServiceAdapter serviceAdapter = const CourierServiceAdapter(),
  }) : _dashboardAdapter = dashboardAdapter,
       _serviceAdapter = serviceAdapter;

  @override
  Future<CourierDashboardData> dashboard() async {
    final result = await Future.wait<dynamic>([
      _client.rpc('courier_get_dashboard'),
      _client.rpc('courier_my_rating'),
    ]);
    final data = <String, dynamic>{
      ...JsonUtils.asMap(result[0]),
      ...JsonUtils.asMap(result[1]),
    };
    return _dashboardAdapter.fromMap(data);
  }

  @override
  Future<void> setAvailability(bool available) async {
    await _client.rpc(
      'courier_set_availability',
      params: {'p_available': available},
    );
  }

  @override
  Future<void> reportPassPayment(String reference) async {
    await _client.rpc(
      'courier_report_pass_payment',
      params: {'p_reference': reference},
    );
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? heading,
    double? speed,
  }) async {
    await _client.rpc(
      'courier_update_location',
      params: {
        'p_latitude': latitude,
        'p_longitude': longitude,
        'p_heading': heading,
        'p_speed': speed,
      },
    );
  }

  @override
  Future<List<CourierService>> myServices({required bool history}) async {
    final result = await _client.rpc(
      'courier_my_services',
      params: {'p_history': history},
    );
    return _serviceAdapter.fromList(result);
  }

  @override
  Future<CourierCertificateData> certificateData() async {
    final result = await _client.rpc('courier_get_service_certificate_data');
    return CourierCertificateData.fromMap(JsonUtils.asMap(result));
  }

  @override
  Future<void> acceptService(String requestId) async {
    await _client.rpc(
      'courier_accept_service',
      params: {'p_request_id': requestId},
    );
  }

  @override
  Future<void> advanceService(String requestId, String nextStatus) async {
    await _client.rpc(
      'courier_advance_service',
      params: {'p_request_id': requestId, 'p_next_status': nextStatus},
    );
  }

  @override
  Future<void> confirmDelivery({
    required String requestId,
    required String code,
    required String photoPath,
    required bool paymentReceived,
  }) async {
    final result = await _client.rpc(
      'courier_confirm_delivery',
      params: {
        'p_request_id': requestId,
        'p_code': code,
        'p_photo_path': photoPath,
        'p_payment_received': paymentReceived,
      },
    );

    final map = JsonUtils.asMap(result);
    if (map['ok'] == true) return;

    if (map['reason'] == 'locked') {
      throw const AppException(
        'Superaste el máximo de intentos. Comunícate con Central.',
      );
    }

    final left = JsonUtils.integer(map['attempts_left']);
    throw AppException('El código no es correcto. Te quedan $left intento(s).');
  }

  @override
  Future<void> updateVehicle({
    required String vehicleType,
    required String vehiclePlate,
  }) async {
    await _client.rpc(
      'courier_update_vehicle',
      params: {'p_vehicle_type': vehicleType, 'p_vehicle_plate': vehiclePlate},
    );
  }

  @override
  Future<void> setQr({
    required String path,
    required String provider,
    required String reference,
  }) async {
    await _client.rpc(
      'courier_set_qr',
      params: {
        'p_qr_path': path,
        'p_provider': provider,
        'p_reference': reference,
      },
    );
  }
}

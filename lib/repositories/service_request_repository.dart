import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/json_utils.dart';
import '../models/delivery_service.dart';
import '../models/service_request.dart';
import '../models/tracking_info.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

const String _requestSelect = '''
  *,
  delivery_services (
    id,
    name,
    description,
    price_mode,
    base_price
  ),
  service_request_assignments (
    id,
    courier_id,
    assigned_at,
    accepted_at,
    completed_at,
    active
  )
''';

abstract class ServiceRequestRepository {
  Future<List<DeliveryService>> services();

  Future<Map<String, dynamic>> create({
    required String requesterType,
    required String deliveryServiceId,
    required String pickupAddress,
    required String pickupContactName,
    required double pickupLatitude,
    required double pickupLongitude,
    required String deliveryAddress,
    String? deliveryContactName,
    required double deliveryLatitude,
    required double deliveryLongitude,
    String? notes,
  });

  Future<void> registerPayment({
    required String requestId,
    required String paymentMethod,
    String? paymentReference,
  });

  Future<void> autoAssign(String requestId);

  Future<Map<String, dynamic>?> findById(String requestId);

  Future<List<ServiceRequest>> mine();
  Future<List<ServiceRequest>> mineInRange({
    required DateTime start,
    required DateTime endExclusive,
  });

  Future<Map<String, dynamic>?> activeOfCurrentUser();

  Future<TrackingInfo> trackingInfo(String requestId);

  Future<void> rateCourier({
    required String requestId,
    required int stars,
    required bool wasFast,
    required bool wasCareful,
  });

  Future<void> cancel(String requestId);

  Future<void> reportIncident(String requestId, String description);
}

class SupabaseServiceRequestRepository implements ServiceRequestRepository {
  final SupabaseClient _client;
  final DeliveryServiceAdapter _serviceAdapter;
  final ServiceRequestAdapter _requestAdapter;

  SupabaseServiceRequestRepository(
    this._client, {
    DeliveryServiceAdapter serviceAdapter = const DeliveryServiceAdapter(),
    ServiceRequestAdapter requestAdapter = const ServiceRequestAdapter(),
  }) : _serviceAdapter = serviceAdapter,
       _requestAdapter = requestAdapter;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw const AuthException('No hay un usuario autenticado.');
    }
    return id;
  }

  @override
  Future<List<DeliveryService>> services() async {
    final rows = await _client
        .from('delivery_services')
        .select()
        .eq('is_active', true)
        .order('name');

    return _serviceAdapter.fromList(rows);
  }

  @override
  Future<Map<String, dynamic>> create({
    required String requesterType,
    required String deliveryServiceId,
    required String pickupAddress,
    required String pickupContactName,
    required double pickupLatitude,
    required double pickupLongitude,
    required String deliveryAddress,
    String? deliveryContactName,
    required double deliveryLatitude,
    required double deliveryLongitude,
    String? notes,
  }) async {
    final response = await _client.rpc(
      'create_service_request_with_contacts',
      params: {
        'p_requester_type': requesterType,
        'p_delivery_service_id': deliveryServiceId,
        'p_pickup_address': pickupAddress,
        'p_pickup_contact_name': pickupContactName,
        'p_pickup_latitude': pickupLatitude,
        'p_pickup_longitude': pickupLongitude,
        'p_delivery_address': deliveryAddress,
        'p_delivery_contact_name': deliveryContactName,
        'p_delivery_latitude': deliveryLatitude,
        'p_delivery_longitude': deliveryLongitude,
        'p_notes': notes,
      },
    );

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    if (response is List && response.isNotEmpty) {
      return Map<String, dynamic>.from(response.first as Map);
    }

    throw const PostgrestException(
      message: 'La solicitud creada no fue devuelta.',
    );
  }

  @override
  Future<void> registerPayment({
    required String requestId,
    required String paymentMethod,
    String? paymentReference,
  }) async {
    final values = <String, dynamic>{'payment_method': paymentMethod};
    if (paymentReference != null) {
      values['payment_reference'] = paymentReference;
    }

    await _client
        .from('service_requests')
        .update(values)
        .eq('id', requestId)
        .select('id')
        .single();
  }

  @override
  Future<void> autoAssign(String requestId) async {
    await _client.rpc(
      'auto_assign_service_request',
      params: {'p_service_request_id': requestId},
    );
  }

  @override
  Future<Map<String, dynamic>?> findById(String requestId) async {
    return _client
        .from('service_requests')
        .select(_requestSelect)
        .eq('id', requestId)
        .maybeSingle();
  }

  @override
  Future<List<ServiceRequest>> mine() async {
    final rows = await _client
        .from('service_requests')
        .select(_requestSelect)
        .eq('requester_id', _userId)
        .order('created_at', ascending: false);

    return _requestAdapter.fromList(rows);
  }

  @override
  Future<List<ServiceRequest>> mineInRange({
    required DateTime start,
    required DateTime endExclusive,
  }) async {
    final result = await _client.rpc(
      'requester_report_services',
      params: {
        'p_start': start.toUtc().toIso8601String(),
        'p_end_exclusive': endExclusive.toUtc().toIso8601String(),
      },
    );
    return _requestAdapter.fromList(result);
  }

  @override
  Future<Map<String, dynamic>?> activeOfCurrentUser() async {
    return _client
        .from('service_requests')
        .select(_requestSelect)
        .eq('requester_id', _userId)
        .inFilter('status', [
          'pendiente',
          'pagado',
          'asignado',
          'aceptado',
          'en_camino',
          'recogido',
          'en_entrega',
        ])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  @override
  Future<TrackingInfo> trackingInfo(String requestId) async {
    final result = await _client.rpc(
      'service_tracking_info',
      params: {'p_request_id': requestId},
    );
    return const TrackingInfoAdapter().fromMap(JsonUtils.asMap(result));
  }

  @override
  Future<void> rateCourier({
    required String requestId,
    required int stars,
    required bool wasFast,
    required bool wasCareful,
  }) async {
    await _client.rpc(
      'requester_rate_courier',
      params: {
        'p_request_id': requestId,
        'p_stars': stars,
        'p_was_fast': wasFast,
        'p_was_careful': wasCareful,
      },
    );
  }

  @override
  Future<void> cancel(String requestId) async {
    await _client.rpc(
      'requester_cancel_service',
      params: {'p_request_id': requestId},
    );
  }

  @override
  Future<void> reportIncident(String requestId, String description) async {
    await _client.rpc(
      'report_incident',
      params: {'p_request_id': requestId, 'p_description': description.trim()},
    );
  }
}

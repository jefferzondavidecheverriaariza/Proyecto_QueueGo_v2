import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/json_utils.dart';
import '../models/business_profile.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

abstract class BusinessRepository {
  Future<BusinessProfile?> mine();

  Future<void> update({
    required String legalName,
    required String commercialName,
    required String nit,
    required String address,
    required String description,
  });

  Future<void> setLogo(String logoUrl);
}

class SupabaseBusinessRepository implements BusinessRepository {
  final SupabaseClient _client;
  final BusinessProfileAdapter _adapter;

  SupabaseBusinessRepository(
    this._client, {
    BusinessProfileAdapter adapter = const BusinessProfileAdapter(),
  }) : _adapter = adapter;

  @override
  Future<BusinessProfile?> mine() async {
    final result = await _client.rpc('business_get_my');
    final map = JsonUtils.asMap(result);
    return map.isEmpty ? null : _adapter.fromMap(map);
  }

  @override
  Future<void> update({
    required String legalName,
    required String commercialName,
    required String nit,
    required String address,
    required String description,
  }) async {
    await _client.rpc('business_update_info', params: {
      'p_legal_name': legalName.trim(),
      'p_commercial_name': commercialName.trim(),
      'p_nit': nit.trim(),
      'p_address': address.trim(),
      'p_description': description.trim(),
    });
  }

  @override
  Future<void> setLogo(String logoUrl) async {
    await _client.rpc('business_set_logo', params: {'p_logo_url': logoUrl});
  }
}

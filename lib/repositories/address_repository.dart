import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/customer_address.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

abstract class AddressRepository {
  Future<List<CustomerAddress>> list(String userId);

  Future<void> create({
    required String userId,
    required String label,
    required String address,
    required double latitude,
    required double longitude,
    required bool makeDefault,
  });

  Future<void> update({
    required String id,
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  });

  Future<void> delete(String id);

  Future<void> setDefault(String userId, String id);
}

class SupabaseAddressRepository implements AddressRepository {
  final SupabaseClient _client;
  final AddressAdapter _adapter;

  SupabaseAddressRepository(
    this._client, {
    AddressAdapter adapter = const AddressAdapter(),
  }) : _adapter = adapter;

  @override
  Future<List<CustomerAddress>> list(String userId) async {
    final rows = await _client
        .from('customer_addresses')
        .select()
        .eq('user_id', userId)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);

    return _adapter.fromList(rows);
  }

  @override
  Future<void> create({
    required String userId,
    required String label,
    required String address,
    required double latitude,
    required double longitude,
    required bool makeDefault,
  }) async {
    if (makeDefault) {
      await _clearDefault(userId);
    }

    await _client.from('customer_addresses').insert({
      'user_id': userId,
      'label': label.trim(),
      'address': address.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'is_default': makeDefault,
    });
  }

  @override
  Future<void> update({
    required String id,
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  }) async {
    await _client.from('customer_addresses').update({
      'label': label.trim(),
      'address': address.trim(),
      'latitude': latitude,
      'longitude': longitude,
    }).eq('id', id);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('customer_addresses').delete().eq('id', id);
  }

  @override
  Future<void> setDefault(String userId, String id) async {
    await _clearDefault(userId);
    await _client
        .from('customer_addresses')
        .update({'is_default': true}).eq('id', id);
  }

  Future<void> _clearDefault(String userId) async {
    await _client
        .from('customer_addresses')
        .update({'is_default': false})
        .eq('user_id', userId)
        .eq('is_default', true);
  }
}

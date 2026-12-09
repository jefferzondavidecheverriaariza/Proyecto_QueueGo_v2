import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/payment_method.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

abstract class PaymentMethodRepository {
  Future<List<PaymentMethod>> list(String userId);

  Future<void> create({
    required String userId,
    required String kind,
    required String label,
    String? provider,
    required bool makeDefault,
  });

  Future<void> update({
    required String id,
    required String kind,
    required String label,
    String? provider,
  });

  Future<void> delete(String id);

  Future<void> setDefault(String userId, String id);
}

class SupabasePaymentMethodRepository implements PaymentMethodRepository {
  final SupabaseClient _client;
  final PaymentMethodAdapter _adapter;

  SupabasePaymentMethodRepository(
    this._client, {
    PaymentMethodAdapter adapter = const PaymentMethodAdapter(),
  }) : _adapter = adapter;

  @override
  Future<List<PaymentMethod>> list(String userId) async {
    final rows = await _client
        .from('payment_methods')
        .select()
        .eq('user_id', userId)
        .order('is_default', ascending: false)
        .order('created_at', ascending: false);

    return _adapter.fromList(rows);
  }

  @override
  Future<void> create({
    required String userId,
    required String kind,
    required String label,
    String? provider,
    required bool makeDefault,
  }) async {
    if (makeDefault) await _clearDefault(userId);

    await _client.from('payment_methods').insert({
      'user_id': userId,
      'kind': kind,
      'label': label.trim(),
      'provider': provider,
      'is_default': makeDefault,
    });
  }

  @override
  Future<void> update({
    required String id,
    required String kind,
    required String label,
    String? provider,
  }) async {
    await _client.from('payment_methods').update({
      'kind': kind,
      'label': label.trim(),
      'provider': provider,
    }).eq('id', id);
  }

  @override
  Future<void> delete(String id) async {
    await _client.from('payment_methods').delete().eq('id', id);
  }

  @override
  Future<void> setDefault(String userId, String id) async {
    await _clearDefault(userId);
    await _client
        .from('payment_methods')
        .update({'is_default': true}).eq('id', id);
  }

  Future<void> _clearDefault(String userId) async {
    await _client
        .from('payment_methods')
        .update({'is_default': false})
        .eq('user_id', userId)
        .eq('is_default', true);
  }
}

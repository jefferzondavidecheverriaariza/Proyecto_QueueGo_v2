import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/json_utils.dart';
import '../models/profile.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

abstract class ProfileRepository {
  Future<Profile?> fetch(String userId);

  /// Solo campos permitidos. role y active están protegidos por trigger en la BD.
  Future<void> update(
    String userId, {
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
  });

  Future<void> setAvatarUrl(String userId, String url);

  /// Crea (si falta) el perfil de negocio/repartidor a partir de los datos del
  /// registro y devuelve su estado de aprobación (aprobado para otros roles).
  Future<String> ensureRoleProfile();
}

class SupabaseProfileRepository implements ProfileRepository {
  final SupabaseClient _client;
  final ProfileAdapter _adapter;

  SupabaseProfileRepository(
    this._client, {
    ProfileAdapter adapter = const ProfileAdapter(),
  }) : _adapter = adapter;

  @override
  Future<Profile?> fetch(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    return row == null ? null : _adapter.fromMap(row);
  }

  @override
  Future<void> update(
    String userId, {
    required String fullName,
    required String documentType,
    required String documentNumber,
    required String phone,
  }) async {
    await _client.from('profiles').update({
      'full_name': fullName.trim(),
      'document_type': documentType,
      'document_number': documentNumber.trim(),
      'phone': phone.trim(),
    }).eq('id', userId);
  }

  @override
  Future<void> setAvatarUrl(String userId, String url) async {
    await _client.from('profiles').update({'avatar_url': url}).eq('id', userId);
  }

  @override
  Future<String> ensureRoleProfile() async {
    final result = await _client.rpc('ensure_role_profile');
    final map = JsonUtils.asMap(result);
    return (map['verification_status'] as String?) ?? 'aprobado';
  }
}

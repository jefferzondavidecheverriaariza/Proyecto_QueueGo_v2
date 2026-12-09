import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';
import '../patterns/structural/adapter/supabase_adapter.dart';

abstract class NotificationRepository {
  Future<List<AppNotification>> list(String userId);
  Future<int> unreadCount(String userId);
  Future<void> markRead(String id);
  Future<void> markAllRead(String userId);
}

class SupabaseNotificationRepository implements NotificationRepository {
  final SupabaseClient _client;
  final NotificationAdapter _adapter;

  SupabaseNotificationRepository(
    this._client, {
    NotificationAdapter adapter = const NotificationAdapter(),
  }) : _adapter = adapter;

  @override
  Future<List<AppNotification>> list(String userId) async {
    final rows = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .neq('type', 'aceptado')
        .order('created_at', ascending: false)
        .limit(60);

    return _adapter.fromList(rows);
  }

  @override
  Future<int> unreadCount(String userId) async {
    final rows = await _client
        .from('notifications')
        .select('id')
        .eq('user_id', userId)
        .neq('type', 'aceptado')
        .eq('is_read', false);

    return (rows as List).length;
  }

  @override
  Future<void> markRead(String id) async {
    await _client.from('notifications').update({'is_read': true}).eq('id', id);
  }

  @override
  Future<void> markAllRead(String userId) async {
    await _client
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }
}

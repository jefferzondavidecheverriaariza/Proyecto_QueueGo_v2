import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import '../models/chat_thread.dart';

abstract class ChatRepository {
  Future<String> openServiceThread(String requestId);
  Future<String> openCentralThread();
  Future<String> openCourierThread(String courierId);
  Future<List<ChatThread>> centralInbox();
  Future<List<ChatMessage>> messages(String threadId);
  Stream<List<ChatMessage>> watchMessages(String threadId);
  Future<void> sendMessage(String threadId, String body);
  Future<void> markRead(String threadId);
  Future<int> unreadCount();
}

class SupabaseChatRepository implements ChatRepository {
  final SupabaseClient _client;

  const SupabaseChatRepository(this._client);

  String _threadId(Object? response) {
    if (response is String && response.isNotEmpty) return response;
    throw const PostgrestException(
      message: 'No se pudo abrir la conversación.',
    );
  }

  @override
  Future<String> openServiceThread(String requestId) async {
    final response = await _client.rpc(
      'qg_open_service_chat',
      params: {'p_request_id': requestId},
    );
    return _threadId(response);
  }

  @override
  Future<String> openCentralThread() async {
    final response = await _client.rpc('qg_open_central_chat');
    return _threadId(response);
  }

  @override
  Future<String> openCourierThread(String courierId) async {
    final response = await _client.rpc(
      'qg_central_open_courier_chat',
      params: {'p_courier_profile_id': courierId},
    );
    return _threadId(response);
  }

  @override
  Future<List<ChatThread>> centralInbox() async {
    final rows = await _client.rpc('qg_central_chat_inbox');
    if (rows is! List) {
      throw const PostgrestException(
        message: 'La bandeja de chat devolvió una respuesta inválida.',
      );
    }
    return rows
        .map((row) => ChatThread.fromMap(Map<String, dynamic>.from(row as Map)))
        .toList();
  }

  @override
  Future<List<ChatMessage>> messages(String threadId) async {
    final rows = await _client
        .from('chat_messages')
        .select()
        .eq('thread_id', threadId)
        .order('created_at', ascending: true);
    return rows
        .map((row) => ChatMessage.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  @override
  Stream<List<ChatMessage>> watchMessages(String threadId) {
    return _client
        .from('chat_messages')
        .stream(primaryKey: ['id'])
        .eq('thread_id', threadId)
        .order('created_at', ascending: true)
        .map(
          (rows) => rows
              .map((row) => ChatMessage.fromMap(Map<String, dynamic>.from(row)))
              .toList(),
        );
  }

  @override
  Future<void> sendMessage(String threadId, String body) async {
    await _client.rpc(
      'qg_send_chat_message',
      params: {'p_thread_id': threadId, 'p_body': body},
    );
  }

  @override
  Future<void> markRead(String threadId) async {
    await _client.rpc('qg_mark_chat_read', params: {'p_thread_id': threadId});
  }

  @override
  Future<int> unreadCount() async {
    final response = await _client.rpc('qg_chat_unread_count');
    if (response is num) return response.toInt();
    throw const PostgrestException(
      message: 'No se pudo consultar los mensajes sin leer.',
    );
  }
}

class ChatMessage {
  final String id;
  final String threadId;
  final String senderId;
  final String senderName;
  final String body;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.senderName,
    required this.body,
    required this.createdAt,
  });

  factory ChatMessage.fromMap(Map<String, dynamic> map) => ChatMessage(
    id: map['id'] as String,
    threadId: map['thread_id'] as String,
    senderId: map['sender_id'] as String,
    senderName: (map['sender_name'] as String?) ?? 'Usuario',
    body: map['body'] as String,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}

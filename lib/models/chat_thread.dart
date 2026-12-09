class ChatThread {
  final String id;
  final String courierId;
  final String courierName;
  final DateTime updatedAt;
  final int unreadCount;

  const ChatThread({
    required this.id,
    required this.courierId,
    required this.courierName,
    required this.updatedAt,
    required this.unreadCount,
  });

  factory ChatThread.fromMap(Map<String, dynamic> map) => ChatThread(
    id: map['thread_id'] as String,
    courierId: map['courier_id'] as String,
    courierName: (map['courier_name'] as String?) ?? 'Repartidor',
    updatedAt: DateTime.parse(map['updated_at'] as String),
    unreadCount: (map['unread_count'] as num?)?.toInt() ?? 0,
  );
}

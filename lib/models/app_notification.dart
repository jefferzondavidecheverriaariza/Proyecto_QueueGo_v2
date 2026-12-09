class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final String? type;
  final String? serviceRequestId;
  final String? conversationId;
  final bool read;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    this.type,
    this.serviceRequestId,
    this.conversationId,
    required this.read,
    required this.createdAt,
  });
}

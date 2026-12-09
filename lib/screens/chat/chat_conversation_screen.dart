import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../models/chat_message.dart';
import '../../widgets/app_feedback.dart';

class ChatConversationScreen extends StatefulWidget {
  final String threadId;
  final String title;
  final bool readOnly;

  const ChatConversationScreen({
    super.key,
    required this.threadId,
    required this.title,
    this.readOnly = false,
  });

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final _facade = ServiceLocator.facade;
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  late Stream<List<ChatMessage>> _messageStream;
  bool _sending = false;
  bool _markingRead = false;
  int _displayedCount = 0;
  String? _lastReadMessageId;

  @override
  void initState() {
    super.initState();
    _messageStream = _facade.watchChatMessages(widget.threadId);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_markRead());
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    if (_markingRead) return;
    _markingRead = true;
    try {
      await _facade.markChatRead(widget.threadId);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      _markingRead = false;
    }
  }

  void _markIncomingRead(List<ChatMessage> messages) {
    final userId = _facade.currentUserId;
    if (userId == null || messages.isEmpty) return;
    final latest = messages.last;
    if (latest.senderId == userId || latest.id == _lastReadMessageId) return;

    _lastReadMessageId = latest.id;
    unawaited(_markRead());
  }

  void _scrollToLatest(int messageCount) {
    if (_displayedCount == messageCount) return;
    _displayedCount = messageCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final body = _messageController.text.trim();
    if (body.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await _facade.sendChatMessage(widget.threadId, body);
      if (mounted && _messageController.text.trim() == body) {
        _messageController.clear();
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _retryStream() {
    setState(() {
      _messageStream = _facade.watchChatMessages(widget.threadId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.readOnly)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Icon(Icons.lock_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (widget.readOnly)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                color: theme.colorScheme.surfaceContainerHighest,
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'El servicio terminó. Puedes consultar el historial, '
                        'pero ya no enviar mensajes.',
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: StreamBuilder<List<ChatMessage>>(
                stream: _messageStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('No pudimos cargar los mensajes.'),
                          TextButton(
                            onPressed: _retryStream,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = [...snapshot.data!]
                    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
                  _markIncomingRead(messages);
                  _scrollToLatest(messages.length);

                  if (messages.isEmpty) {
                    return const Center(
                      child: Text('Envía un mensaje para iniciar el chat.'),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => _MessageBubble(
                      message: messages[index],
                      isMine: messages[index].senderId == _facade.currentUserId,
                    ),
                  );
                },
              ),
            ),
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        enabled: !_sending,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: 2000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          hintText: 'Escribe un mensaje…',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Enviar mensaje',
                      onPressed:
                          _sending || _messageController.text.trim().isEmpty
                          ? null
                          : _send,
                      icon: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMine;

  const _MessageBubble({required this.message, required this.isMine});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isMine
        ? theme.colorScheme.primary
        : theme.colorScheme.surfaceContainerHighest;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    message.senderName,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              Text(
                message.body,
                style: TextStyle(
                  color: isMine ? theme.colorScheme.onPrimary : null,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  TimeOfDay.fromDateTime(
                    message.createdAt.toLocal(),
                  ).format(context),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: isMine
                        ? theme.colorScheme.onPrimary.withValues(alpha: 0.75)
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

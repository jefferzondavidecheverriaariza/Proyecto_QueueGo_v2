import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../widgets/app_feedback.dart';

class ChatAccessButton extends StatefulWidget {
  final String tooltip;
  final VoidCallback onPressed;

  const ChatAccessButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  State<ChatAccessButton> createState() => _ChatAccessButtonState();
}

class _ChatAccessButtonState extends State<ChatAccessButton> {
  final _facade = ServiceLocator.facade;
  int _unread = 0;
  bool _errorShown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadUnread();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _loadUnread());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadUnread() async {
    try {
      final count = await _facade.unreadChatCount();
      if (mounted) setState(() => _unread = count);
    } catch (e) {
      if (mounted && !_errorShown) {
        _errorShown = true;
        AppFeedback.error(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'queuego-chat-access',
      tooltip: widget.tooltip,
      onPressed: widget.onPressed,
      child: Badge(
        isLabelVisible: _unread > 0,
        label: Text(_unread > 9 ? '9+' : '$_unread'),
        child: const Icon(Icons.chat_bubble_outline_rounded),
      ),
    );
  }
}

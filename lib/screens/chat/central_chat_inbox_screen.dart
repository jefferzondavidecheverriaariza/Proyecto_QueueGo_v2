import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../models/admin_models.dart';
import '../../models/chat_thread.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import 'chat_conversation_screen.dart';

class CentralChatInboxScreen extends StatefulWidget {
  const CentralChatInboxScreen({super.key});

  @override
  State<CentralChatInboxScreen> createState() => _CentralChatInboxScreenState();
}

class _CentralChatInboxScreenState extends State<CentralChatInboxScreen> {
  final _facade = ServiceLocator.facade;

  List<ChatThread> _threads = [];
  bool _loading = true;
  bool _failed = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final threads = await _facade.centralChatInbox();
      if (!mounted) return;
      setState(() {
        _threads = threads;
        _loading = false;
        _failed = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _loading = false;
          _failed = true;
        });
        AppFeedback.error(context, e);
      }
    }
  }

  Future<void> _open(ChatThread thread) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ChatConversationScreen(
          threadId: thread.id,
          title: thread.courierName,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _startChat() async {
    try {
      final couriers = await ServiceLocator.central.couriers();
      if (!mounted) return;
      final selected = await showModalBottomSheet<AdminCourier>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Iniciar chat con un repartidor')),
              for (final courier in couriers)
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.two_wheeler_outlined),
                  ),
                  title: Text(courier.name),
                  onTap: () => Navigator.pop(context, courier),
                ),
            ],
          ),
        ),
      );
      if (selected == null || !mounted) return;

      final threadId = await _facade.openCourierChat(selected.id);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChatConversationScreen(threadId: threadId, title: selected.name),
        ),
      );
      if (mounted) _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats con repartidores'),
        actions: [
          IconButton(
            tooltip: 'Nuevo chat',
            onPressed: _startChat,
            icon: const Icon(Icons.person_add_alt_1_rounded),
          ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No pudimos cargar los chats',
              action: FilledButton(
                onPressed: _load,
                child: const Text('Reintentar'),
              ),
            )
          : _threads.isEmpty
          ? const EmptyState(
              icon: Icons.forum_outlined,
              title: 'Aún no hay conversaciones',
              message:
                  'Cuando un repartidor escriba a Central, su chat aparecerá aquí.',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _threads.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final thread = _threads[index];
                  return ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        thread.courierName.isEmpty
                            ? 'R'
                            : thread.courierName.substring(0, 1).toUpperCase(),
                      ),
                    ),
                    title: Text(
                      thread.courierName,
                      style: TextStyle(
                        fontWeight: thread.unreadCount > 0
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                    subtitle: const Text('Chat privado con este repartidor'),
                    trailing: thread.unreadCount > 0
                        ? Badge(label: Text('${thread.unreadCount}'))
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: () => _open(thread),
                  );
                },
              ),
            ),
    );
  }
}

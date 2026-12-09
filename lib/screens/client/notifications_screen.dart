import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/app_notification.dart';
import '../../models/service_request.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../chat/chat_conversation_screen.dart';
import 'service_tracking_screen.dart';

/// Se abre desde la campana del encabezado (no existe dentro del Perfil).
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _facade = ServiceLocator.facade;

  List<AppNotification> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final items = await _facade.notifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _markAll() async {
    try {
      await _facade.markAllNotificationsRead();
      await _load();
    } catch (e) {
      if (!mounted) return;
      AppFeedback.error(context, e);
      return;
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.read) {
      try {
        await _facade.markNotificationRead(n.id);
      } catch (_) {
        // No impide abrir el servicio.
      }
    }

    if (!mounted) return;

    if (n.conversationId != null) {
      try {
        var readOnly = true;
        if (n.serviceRequestId != null) {
          final row = await _facade.requestById(n.serviceRequestId!);
          if (row != null) {
            readOnly = !ServiceRequest.fromMap(row).isActive;
          }
        }

        if (!mounted) return;
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => ChatConversationScreen(
              threadId: n.conversationId!,
              title: 'Chat del servicio',
              readOnly: readOnly,
            ),
          ),
        );
        if (mounted) _load();
        return;
      } catch (e) {
        if (!mounted) return;
        AppFeedback.error(context, e);
        return;
      }
    }

    final requestId = n.serviceRequestId;
    if (requestId != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ServiceTrackingScreen(requestId: requestId),
        ),
      );
    }

    if (mounted) _load();
  }

  IconData _icon(String? type) {
    switch (type) {
      case 'asignado':
        return Icons.person_pin_circle_outlined;
      case 'en_camino':
        return Icons.two_wheeler_outlined;
      case 'entregado':
      case 'completado':
        return Icons.check_circle_outline;
      case 'cancelado':
        return Icons.cancel_outlined;
      case 'pagado':
        return Icons.payments_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUnread = _items.any((n) => !n.read);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notificaciones'),
        actions: [
          if (hasUnread)
            TextButton(onPressed: _markAll, child: const Text('Marcar todas')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No pudimos cargar tus notificaciones',
              action: FilledButton(
                onPressed: _load,
                child: const Text('Reintentar'),
              ),
            )
          : _items.isEmpty
          ? const EmptyState(
              icon: Icons.notifications_none_outlined,
              title: 'No tienes notificaciones',
              message: 'Aquí verás los cambios importantes de tus servicios.',
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.separated(
                itemCount: _items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final n = _items[i];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: n.read
                          ? theme.colorScheme.surfaceContainerHighest
                          : theme.colorScheme.primary.withValues(alpha: 0.14),
                      child: Icon(
                        _icon(n.type),
                        color: n.read
                            ? theme.colorScheme.outline
                            : theme.colorScheme.primary,
                      ),
                    ),
                    title: Text(
                      n.title,
                      style: TextStyle(
                        fontWeight: n.read ? FontWeight.w500 : FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      '${n.body}\n${Formatters.dateTime(n.createdAt)}',
                    ),
                    isThreeLine: true,
                    onTap: () => _open(n),
                  );
                },
              ),
            ),
    );
  }
}

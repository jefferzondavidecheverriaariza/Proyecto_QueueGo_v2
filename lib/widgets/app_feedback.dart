import 'package:flutter/material.dart';

import '../core/utils/app_error.dart';
import '../services/permission_service.dart';

/// Mensajes consistentes para el usuario (nunca errores técnicos).
class AppFeedback {
  AppFeedback._();

  static void success(BuildContext context, String message) {
    _show(context, message, error: false);
  }

  static void error(BuildContext context, Object error) {
    final message = ErrorMapper.friendly(error);

    if (error is AppPermissionException && error.permanent) {
      _permissionDialog(context, message);
      return;
    }

    _show(context, message, error: true);
  }

  static void info(BuildContext context, String message) {
    _show(context, message, error: false);
  }

  static void _show(BuildContext context, String message, {required bool error}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final scheme = Theme.of(context).colorScheme;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? scheme.error : null,
        ),
      );
  }

  static Future<void> _permissionDialog(
    BuildContext context,
    String message,
  ) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Permiso necesario'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await const PermissionService().openSettings();
            },
            child: const Text('Abrir ajustes'),
          ),
        ],
      ),
    );
  }

  /// Diálogo de confirmación genérico.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirmar',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return result ?? false;
  }
}

import 'package:flutter/material.dart';

import '../../widgets/neon/app_backdrop.dart';

import '../../core/constants/app_constants.dart';
import '../../widgets/queuego_logo.dart';
import '../../widgets/neon/neon_button.dart';

/// Se muestra a negocios y repartidores hasta que Central apruebe su cuenta.
class PendingApprovalScreen extends StatelessWidget {
  final String role;
  final String status;
  final VoidCallback onRefresh;
  final VoidCallback onSignOut;

  const PendingApprovalScreen({
    super.key,
    required this.role,
    required this.status,
    required this.onRefresh,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rejected = status == Verification.rechazado;

    return AppBackdrop(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const QueueGoLogo(height: 56),
                  const SizedBox(height: 28),
                  Icon(
                    rejected
                        ? Icons.highlight_off_rounded
                        : Icons.hourglass_top_rounded,
                    size: 64,
                    color: rejected
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    rejected
                        ? 'Tu solicitud fue rechazada'
                        : 'Tu cuenta está en revisión',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    rejected
                        ? 'Central no aprobó tu cuenta de ${Roles.label(role).toLowerCase()}. '
                            'Comunícate con QueueGo para más información.'
                        : 'Central revisará tu cuenta de ${Roles.label(role).toLowerCase()} '
                            'y te dará acceso cuando la apruebe.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  NeonButton.icon(
                    onPressed: onRefresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Revisar estado'),
                  ),
                  TextButton(
                    onPressed: onSignOut,
                    child: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

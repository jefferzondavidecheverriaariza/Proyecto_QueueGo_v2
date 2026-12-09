import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/profile.dart';
import '../../repositories/auth_repository.dart';
import '../business/business_dashboard.dart';
import '../central/central_dashboard.dart';
import '../client/client_dashboard.dart';
import '../courier/courier_dashboard.dart';
import 'login_screen.dart';
import 'pending_approval_screen.dart';
import 'reset_password_screen.dart';

/// Decide qué ver según la sesión: login, cambio de contraseña (enlace de
/// recuperación) o el panel que corresponde al rol.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _facade = ServiceLocator.facade;

  late final StreamSubscription<AuthStatus> _subscription;
  String? _userId;
  bool _recovering = false;

  @override
  void initState() {
    super.initState();

    _userId = _facade.currentUserId;

    _subscription = _facade.authChanges.listen((status) {
      if (!mounted) return;

      setState(() {
        _userId = status.userId;

        if (status.type == AuthEventType.passwordRecovery) {
          _recovering = true;
        } else if (status.type == AuthEventType.signedOut) {
          _recovering = false;
        }
      });
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_recovering && _userId != null) {
      return ResetPasswordScreen(
        onFinished: () => setState(() => _recovering = false),
      );
    }

    if (_userId == null) {
      return const LoginScreen();
    }

    return RoleRouter(key: ValueKey(_userId));
  }
}

class _RoleState {
  final Profile? profile;
  final String verification;

  const _RoleState(this.profile, this.verification);
}

/// Carga el perfil, verifica la aprobación (negocio / repartidor) y muestra
/// el panel que corresponde al rol.
class RoleRouter extends StatefulWidget {
  const RoleRouter({super.key});

  @override
  State<RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<RoleRouter> {
  final _facade = ServiceLocator.facade;

  late Future<_RoleState> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_RoleState> _load() async {
    final profile = await _facade.currentProfile();

    var verification = Verification.aprobado;
    if (profile != null &&
        (profile.role == Roles.negocio || profile.role == Roles.repartidor)) {
      verification = await _facade.roleVerificationStatus();
    }

    return _RoleState(profile, verification);
  }

  void _retry() {
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_RoleState>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final profile = snapshot.data?.profile;

        if (snapshot.hasError || profile == null) {
          return _Message(
            icon: Icons.cloud_off_outlined,
            title: 'No pudimos cargar tu perfil',
            message: 'Revisa tu conexión e inténtalo de nuevo.',
            onRetry: _retry,
            onSignOut: () => _facade.signOut(),
          );
        }

        if (!profile.active) {
          return _Message(
            icon: Icons.block_outlined,
            title: 'Cuenta desactivada',
            message: 'Comunícate con QueueGo para reactivar tu cuenta.',
            onSignOut: () => _facade.signOut(),
          );
        }

        final verification = snapshot.data!.verification;

        if (verification != Verification.aprobado) {
          return PendingApprovalScreen(
            role: profile.role,
            status: verification,
            onRefresh: _retry,
            onSignOut: () => _facade.signOut(),
          );
        }

        switch (profile.role) {
          case Roles.central:
            return const CentralDashboard();
          case Roles.negocio:
            return const BusinessDashboard();
          case Roles.repartidor:
            return const CourierDashboard();
          default:
            return const ClientDashboard();
        }
      },
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback onSignOut;

  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 64, color: theme.colorScheme.outline),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                if (onRetry != null)
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Reintentar'),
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
    );
  }
}

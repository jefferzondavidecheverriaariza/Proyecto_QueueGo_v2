import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/responsive_nav_shell.dart';
import 'client_activity_tab.dart';
import 'client_home_tab.dart';
import 'client_services_tab.dart';
import 'profile_screen.dart';

/// Contenedor del cliente: Inicio · Servicios · Actividad · Perfil.
class ClientDashboard extends StatefulWidget {
  const ClientDashboard({super.key});

  @override
  State<ClientDashboard> createState() => _ClientDashboardState();
}

class _ClientDashboardState extends State<ClientDashboard> {
  final _facade = ServiceLocator.facade;

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<Profile?> _profile = ValueNotifier<Profile?>(null);
  final ValueNotifier<int> _unread = ValueNotifier<int>(0);

  /// Se incrementa cuando hay que recargar listas (nuevo servicio, cambios).
  final ValueNotifier<int> _refresh = ValueNotifier<int>(0);
  Timer? _notificationTimer;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    refreshUnread();
    _notificationTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => refreshUnread(),
    );
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    _tab.dispose();
    _profile.dispose();
    _unread.dispose();
    _refresh.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      _profile.value = await _facade.currentProfile();
    } catch (_) {
      // Las pestañas muestran un nombre genérico si no se pudo cargar.
    }
  }

  Future<void> refreshUnread() async {
    try {
      _unread.value = await _facade.unreadNotificationCount();
    } catch (_) {
      // El contador es informativo; se ignora el error.
    }
  }

  void _reloadLists() {
    _refresh.value++;
    refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final factory = RoleUiFactory.forRole(Roles.cliente);

    return ResponsiveNavShell(
      controller: _tab,
      items: factory.createNavigation(),
      pages: [
        ClientHomeTab(
          profile: _profile,
          unread: _unread,
          refresh: _refresh,
          welcome: factory.createWelcome,
          onUnreadChanged: refreshUnread,
          onOpenProfile: () => _tab.value = 3,
          onOpenServices: () => _tab.value = 1,
          onOpenActivity: () => _tab.value = 2,
          onChanged: _reloadLists,
        ),
        ClientServicesTab(onChanged: _reloadLists),
        ClientActivityTab(refresh: _refresh, onChanged: _reloadLists),
        ProfileScreen(profile: _profile),
      ],
    );
  }
}

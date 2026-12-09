import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/profile_menu_item.dart';
import '../../widgets/responsive_nav_shell.dart';
import '../client/client_activity_tab.dart';
import '../client/client_home_tab.dart';
import '../client/client_services_tab.dart';
import '../client/profile_screen.dart';
import 'business_info_screen.dart';
import 'business_reports_tab.dart';

/// Panel del negocio: Inicio · Servicios · Actividad · Reportes · Perfil.
class BusinessDashboard extends StatefulWidget {
  const BusinessDashboard({super.key});

  @override
  State<BusinessDashboard> createState() => _BusinessDashboardState();
}

class _BusinessDashboardState extends State<BusinessDashboard> {
  final _facade = ServiceLocator.facade;

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<Profile?> _profile = ValueNotifier<Profile?>(null);
  final ValueNotifier<int> _unread = ValueNotifier<int>(0);
  final ValueNotifier<int> _refresh = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _refreshUnread();
  }

  @override
  void dispose() {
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
      // Las pestañas usan un nombre genérico si no se pudo cargar.
    }
  }

  Future<void> _refreshUnread() async {
    try {
      _unread.value = await _facade.unreadNotificationCount();
    } catch (_) {
      // Contador informativo.
    }
  }

  void _reload() {
    _refresh.value++;
    _refreshUnread();
  }

  @override
  Widget build(BuildContext context) {
    final factory = RoleUiFactory.forRole(Roles.negocio);

    return ResponsiveNavShell(
      controller: _tab,
      items: factory.createNavigation(),
      pages: [
        ClientHomeTab(
          requesterType: Roles.negocio,
          showSpend: true,
          profile: _profile,
          unread: _unread,
          refresh: _refresh,
          welcome: factory.createWelcome,
          onUnreadChanged: _refreshUnread,
          onOpenProfile: () => _tab.value = 4,
          onOpenServices: () => _tab.value = 1,
          onOpenActivity: () => _tab.value = 2,
          onChanged: _reload,
        ),
        ClientServicesTab(requesterType: Roles.negocio, onChanged: _reload),
        ClientActivityTab(refresh: _refresh, onChanged: _reload),
        BusinessReportsTab(refresh: _refresh),
        ProfileScreen(
          profile: _profile,
          extraItems: (context, open) => [
            ProfileMenuItem(
              icon: Icons.storefront_outlined,
              title: 'Datos del negocio',
              subtitle: 'Información y logo',
              onTap: () => open(const BusinessInfoScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

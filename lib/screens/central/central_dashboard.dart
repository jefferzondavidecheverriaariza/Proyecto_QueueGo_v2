import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/responsive_nav_shell.dart';
import '../chat/chat_access_button.dart';
import '../chat/central_chat_inbox_screen.dart';
import 'central_config_tab.dart';
import 'central_courier_map_tab.dart';
import 'central_home_tab.dart';
import 'central_services_tab.dart';
import 'central_users_tab.dart';

/// Panel de Central: Panel · Usuarios · Servicios · Mapa · Configuración.
/// Central SUPERVISA la operación; no asigna repartidores manualmente.
class CentralDashboard extends StatefulWidget {
  const CentralDashboard({super.key});

  @override
  State<CentralDashboard> createState() => _CentralDashboardState();
}

class _CentralDashboardState extends State<CentralDashboard> {
  final _facade = ServiceLocator.facade;

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<Profile?> _profile = ValueNotifier<Profile?>(null);
  final ValueNotifier<int> _refresh = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _tab.dispose();
    _profile.dispose();
    _refresh.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      _profile.value = await _facade.currentProfile();
    } catch (_) {
      // Se usa un nombre genérico.
    }
  }

  void _reload() => _refresh.value++;

  Future<void> _openChats() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const CentralChatInboxScreen()),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final factory = RoleUiFactory.forRole(Roles.central);

    return ResponsiveNavShell(
      controller: _tab,
      items: factory.createNavigation(),
      floatingActionButton: ChatAccessButton(
        tooltip: 'Chats con repartidores',
        onPressed: _openChats,
      ),
      pages: [
        CentralHomeTab(
          profile: _profile,
          refresh: _refresh,
          welcome: factory.createWelcome,
          onSelectTab: (index) => _tab.value = index,
          onChanged: _reload,
        ),
        CentralUsersTab(refresh: _refresh, onChanged: _reload),
        CentralServicesTab(refresh: _refresh),
        CentralCourierMapTab(refresh: _refresh),
        CentralConfigTab(refresh: _refresh, onChanged: _reload),
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../models/courier_dashboard.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/profile_menu_item.dart';
import '../../widgets/responsive_nav_shell.dart';
import '../chat/chat_access_button.dart';
import '../chat/chat_conversation_screen.dart';
import '../client/profile_screen.dart';
import 'courier_history_tab.dart';
import 'courier_home_tab.dart';
import 'courier_pass_screen.dart';
import 'courier_qr_screen.dart';
import 'courier_services_tab.dart';
import 'courier_vehicle_screen.dart';

/// Panel del repartidor: Inicio · Servicios · Historial · Perfil.
class CourierDashboard extends StatefulWidget {
  const CourierDashboard({super.key});

  @override
  State<CourierDashboard> createState() => _CourierDashboardState();
}

class _CourierDashboardState extends State<CourierDashboard> {
  final _facade = ServiceLocator.facade;
  final _courier = ServiceLocator.courier;

  final ValueNotifier<int> _tab = ValueNotifier<int>(0);
  final ValueNotifier<Profile?> _profile = ValueNotifier<Profile?>(null);
  final ValueNotifier<CourierDashboardData?> _data =
      ValueNotifier<CourierDashboardData?>(null);
  final ValueNotifier<int> _refresh = ValueNotifier<int>(0);

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadDashboard();

    // Actualiza servicios asignados y estado del pase cada 20 segundos.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      _refresh.value++;
      _loadDashboard();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _courier.dispose();
    _tab.dispose();
    _profile.dispose();
    _data.dispose();
    _refresh.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      _profile.value = await _facade.currentProfile();
    } catch (_) {
      // Se usa un nombre genérico si no se pudo cargar.
    }
  }

  Future<void> _loadDashboard() async {
    try {
      final data = await _courier.dashboard();
      _data.value = data;

      // Si ya estaba disponible, retoma el envío de ubicación.
      if (data.available && !_courier.reporter.running && mounted) {
        await _courier.reporter.start(
          onError: (e) {
            if (mounted) AppFeedback.error(context, e);
          },
        );
      }
    } catch (_) {
      // El panel conserva los últimos datos conocidos.
    }
  }

  void _reload() {
    _refresh.value++;
    _loadDashboard();
  }

  Future<void> _openCentralChat() async {
    try {
      final threadId = await _facade.openCentralChat();
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            threadId: threadId,
            title: 'Chat con Central',
          ),
        ),
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final factory = RoleUiFactory.forRole(Roles.repartidor);

    return ResponsiveNavShell(
      controller: _tab,
      items: factory.createNavigation(),
      floatingActionButton: ChatAccessButton(
        tooltip: 'Chat con Central',
        onPressed: _openCentralChat,
      ),
      pages: [
        CourierHomeTab(
          profile: _profile,
          data: _data,
          refresh: _refresh,
          welcome: factory.createWelcome,
          onChanged: _reload,
          onOpenServices: () => _tab.value = 1,
          onOpenHistory: () => _tab.value = 2,
        ),
        CourierServicesTab(data: _data, refresh: _refresh, onChanged: _reload),
        CourierHistoryTab(data: _data, refresh: _refresh),
        ProfileScreen(
          profile: _profile,
          showAddresses: false,
          showPaymentMethods: false,
          extraItems: (context, open) => [
            ProfileMenuItem(
              icon: Icons.two_wheeler_outlined,
              title: 'Mi vehículo',
              subtitle: 'Tipo de vehículo y placa',
              onTap: () async {
                await open(CourierVehicleScreen(data: _data));
                _reload();
              },
            ),
            ProfileMenuItem(
              icon: Icons.qr_code_2_rounded,
              title: 'Mi QR de pago',
              subtitle: 'Para que te paguen los servicios',
              onTap: () async {
                await open(CourierQrScreen(data: _data));
                _reload();
              },
            ),
            ProfileMenuItem(
              icon: Icons.confirmation_number_outlined,
              title: 'Pase diario',
              subtitle: 'Estado y pago del pase',
              onTap: () async {
                await open(CourierPassScreen(data: _data));
                _reload();
              },
            ),
          ],
        ),
      ],
    );
  }
}

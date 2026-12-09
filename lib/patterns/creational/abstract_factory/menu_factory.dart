import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';

/// Producto 1: destino de navegación.
class NavItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

/// Producto 2: textos de bienvenida propios del rol.
class RoleWelcome {
  final String title;
  final String subtitle;

  const RoleWelcome({required this.title, required this.subtitle});
}

/// ABSTRACT FACTORY: cada rol crea su FAMILIA de elementos de interfaz
/// (menú de navegación + bienvenida) que deben ser coherentes entre sí.
abstract class RoleUiFactory {
  const RoleUiFactory();

  String get role;

  List<NavItem> createNavigation();

  RoleWelcome createWelcome(String firstName);

  static RoleUiFactory forRole(String role) {
    switch (role) {
      case Roles.negocio:
        return const BusinessUiFactory();
      case Roles.repartidor:
        return const CourierUiFactory();
      case Roles.central:
        return const CentralUiFactory();
      default:
        return const ClientUiFactory();
    }
  }
}

class ClientUiFactory extends RoleUiFactory {
  const ClientUiFactory();

  @override
  String get role => Roles.cliente;

  @override
  List<NavItem> createNavigation() => const [
    NavItem(
      label: 'Inicio',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    NavItem(
      label: 'Servicios',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    NavItem(
      label: 'Actividad',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    NavItem(
      label: 'Perfil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  RoleWelcome createWelcome(String firstName) =>
      RoleWelcome(title: 'Hola, $firstName', subtitle: '¿Qué necesitas hoy?');
}

class BusinessUiFactory extends RoleUiFactory {
  const BusinessUiFactory();

  @override
  String get role => Roles.negocio;

  @override
  List<NavItem> createNavigation() => const [
    NavItem(
      label: 'Inicio',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront_rounded,
    ),
    NavItem(
      label: 'Servicios',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
    NavItem(
      label: 'Actividad',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
    NavItem(
      label: 'Reportes',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
    ),
    NavItem(
      label: 'Perfil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  RoleWelcome createWelcome(String firstName) => RoleWelcome(
    title: firstName,
    subtitle: 'Gestiona los domicilios de tu negocio',
  );
}

class CourierUiFactory extends RoleUiFactory {
  const CourierUiFactory();

  @override
  String get role => Roles.repartidor;

  @override
  List<NavItem> createNavigation() => const [
    NavItem(
      label: 'Inicio',
      icon: Icons.two_wheeler_outlined,
      selectedIcon: Icons.two_wheeler_rounded,
    ),
    NavItem(
      label: 'Servicios',
      icon: Icons.local_shipping_outlined,
      selectedIcon: Icons.local_shipping_rounded,
    ),
    NavItem(
      label: 'Historial',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history_rounded,
    ),
    NavItem(
      label: 'Perfil',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  RoleWelcome createWelcome(String firstName) => RoleWelcome(
    title: 'Hola, $firstName',
    subtitle: 'Tus servicios asignados',
  );
}

class CentralUiFactory extends RoleUiFactory {
  const CentralUiFactory();

  @override
  String get role => Roles.central;

  @override
  List<NavItem> createNavigation() => const [
    NavItem(
      label: 'Panel',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
    ),
    NavItem(
      label: 'Usuarios',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
    ),
    NavItem(
      label: 'Servicios',
      icon: Icons.local_shipping_outlined,
      selectedIcon: Icons.local_shipping_rounded,
    ),
    NavItem(
      label: 'Mapa',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map_rounded,
    ),
    NavItem(
      label: 'Configuración',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  @override
  RoleWelcome createWelcome(String firstName) => RoleWelcome(
    title: 'Central · $firstName',
    subtitle: 'Supervisión de la operación',
  );
}

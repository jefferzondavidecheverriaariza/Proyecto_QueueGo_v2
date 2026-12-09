import 'package:flutter/material.dart';

import '../core/theme/neon_palette.dart';
import '../patterns/creational/abstract_factory/menu_factory.dart';
import 'neon/app_backdrop.dart';

/// Navegación adaptable: barra flotante de cristal en teléfono y
/// NavigationRail en tablet / PC. Los destinos vienen de una RoleUiFactory.
/// [controller] permite cambiar de pestaña desde dentro de una pantalla.
class ResponsiveNavShell extends StatelessWidget {
  final List<NavItem> items;
  final List<Widget> pages;
  final ValueNotifier<int> controller;
  final Widget? floatingActionButton;

  const ResponsiveNavShell({
    super.key,
    required this.items,
    required this.pages,
    required this.controller,
    this.floatingActionButton,
  }) : assert(items.length == pages.length);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: controller,
      builder: (context, index, _) {
        final body = IndexedStack(index: index, children: pages);

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 720;

            if (wide) {
              return Scaffold(
                backgroundColor: Colors.transparent,
                floatingActionButton: floatingActionButton,
                floatingActionButtonLocation:
                    FloatingActionButtonLocation.endFloat,
                body: AppBackdrop(
                  child: SafeArea(
                    child: Row(
                      children: [
                        NavigationRail(
                          backgroundColor: Colors.transparent,
                          selectedIndex: index,
                          labelType: NavigationRailLabelType.all,
                          indicatorColor: Neon.violet.withValues(alpha: 0.35),
                          onDestinationSelected: (i) => controller.value = i,
                          destinations: [
                            for (final item in items)
                              NavigationRailDestination(
                                icon: Icon(item.icon),
                                selectedIcon: Icon(item.selectedIcon),
                                label: Text(item.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: body,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return Scaffold(
              backgroundColor: Colors.transparent,
              floatingActionButton: floatingActionButton,
              floatingActionButtonLocation: floatingActionButton == null
                  ? FloatingActionButtonLocation.endFloat
                  : const _AboveBottomNavFabLocation(),
              body: AppBackdrop(
                child: Column(
                  children: [
                    Expanded(child: SafeArea(bottom: false, child: body)),
                    SafeArea(
                      top: false,
                      child: _GlassNavBar(
                        items: items,
                        index: index,
                        onSelected: (i) => controller.value = i,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AboveBottomNavFabLocation extends FloatingActionButtonLocation {
  const _AboveBottomNavFabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    final bottomRight = FloatingActionButtonLocation.endFloat.getOffset(
      scaffoldGeometry,
    );
    return bottomRight + const Offset(0, -100);
  }
}

class _GlassNavBar extends StatelessWidget {
  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  const _GlassNavBar({
    required this.items,
    required this.index,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Neon.isDark(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: dark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: dark ? Colors.white.withValues(alpha: 0.12) : Colors.white,
        ),
        boxShadow: [
          BoxShadow(
            color: Neon.violet.withValues(alpha: dark ? 0.28 : 0.16),
            blurRadius: 26,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _NavButton(
                item: items[i],
                selected: i == index,
                onTap: () => onSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inactive = theme.colorScheme.onSurfaceVariant;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        height: 54,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          gradient: selected ? Neon.brand : null,
          borderRadius: BorderRadius.circular(22),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Neon.violet.withValues(alpha: 0.55),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? item.selectedIcon : item.icon,
              size: 22,
              color: selected ? Colors.white : inactive,
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  color: selected ? Colors.white : inactive,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

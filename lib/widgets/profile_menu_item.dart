import 'package:flutter/material.dart';

import '../core/theme/neon_palette.dart';
import 'neon/action_tile.dart';

/// Opción de menú de los perfiles (se muestra como mosaico neón).
class ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;

  const ProfileMenuItem({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = Neon.violet,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ActionTile(
      icon: icon,
      title: title,
      subtitle: subtitle,
      color: color,
      onTap: onTap,
      compact: true,
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import 'glass_card.dart';

/// Mosaico de menú: ícono con brillo + título (+ subtítulo).
class ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback? onTap;
  final bool compact;

  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = Neon.violet,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final box = compact ? 38.0 : 46.0;

    final iconBox = Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.55)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.45),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: compact ? 20 : 24),
    );
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            maxLines: compact ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );

    return GlassCard(
      onTap: onTap,
      padding: EdgeInsets.all(compact ? 10 : 16),
      child: compact
          ? Row(
              children: [
                iconBox,
                const SizedBox(width: 10),
                Expanded(child: labels),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [iconBox, labels],
            ),
    );
  }
}

/// Distribuye mosaicos en 2 o más columnas según el ancho (sin scroll propio).
class MenuGrid extends StatelessWidget {
  final List<Widget> children;
  final double tileHeight;
  final double minTileWidth;
  final double gap;

  const MenuGrid({
    super.key,
    required this.children,
    this.tileHeight = 96,
    this.minTileWidth = 150,
    this.gap = 12,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        var columns = (constraints.maxWidth / minTileWidth).floor();
        if (columns < 2) columns = 2;
        if (columns > 6) columns = 6;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: width, height: tileHeight, child: child),
          ],
        );
      },
    );
  }
}

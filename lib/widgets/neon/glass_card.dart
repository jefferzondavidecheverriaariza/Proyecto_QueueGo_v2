import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import 'neon_pressable.dart';

/// Tarjeta translúcida tipo "cristal". Si recibe [onTap], brilla al presionarla.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Gradient? gradient;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.onTap,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Neon.isDark(context);

    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null
            ? (dark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.white.withValues(alpha: 0.78))
            : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: dark
              ? Colors.white.withValues(alpha: 0.10)
              : Colors.white.withValues(alpha: 0.9),
        ),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: Neon.violet.withValues(alpha: 0.10),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
      ),
      child: child,
    );

    if (onTap == null) return card;

    return NeonPressable(radius: radius, onTap: onTap, child: card);
  }
}

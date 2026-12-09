import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';

/// Fondo con degradado y manchas de luz neón.
class AppBackdrop extends StatelessWidget {
  final Widget child;

  const AppBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Neon.isDark(context);
    final strength = dark ? 1.0 : 0.45;

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [Neon.bgDark, Neon.bgDark2]
                    : const [Neon.bgLight, Neon.bgLight2],
              ),
            ),
          ),
        ),
        Positioned(
          top: -90,
          right: -70,
          child: _Blob(color: Neon.violet, size: 280, alpha: 0.38 * strength),
        ),
        Positioned(
          bottom: -120,
          left: -90,
          child: _Blob(color: Neon.cyan, size: 320, alpha: 0.20 * strength),
        ),
        Positioned(
          top: 280,
          left: -130,
          child: _Blob(color: Neon.pink, size: 240, alpha: 0.13 * strength),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  final Color color;
  final double size;
  final double alpha;

  const _Blob({required this.color, required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

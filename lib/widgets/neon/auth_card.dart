import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import '../queuego_logo.dart';

/// Tarjeta de las pantallas de acceso: fondo oscuro, borde con degradado
/// brillante y una ola morada abajo.
class AuthCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AuthCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(22, 26, 22, 44),
  });

  @override
  Widget build(BuildContext context) {
    final dark = Neon.isDark(context);

    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          colors: [Color(0xFF6A5BFF), Color(0xFFB04BFF), Color(0xFF3B2F85)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Neon.violet.withValues(alpha: dark ? 0.38 : 0.22),
            blurRadius: 40,
            spreadRadius: -6,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28.6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: dark
                  ? const [Color(0xFF120D32), Color(0xFF0B0822)]
                  : const [Colors.white, Color(0xFFF1ECFF)],
            ),
          ),
          child: Stack(
            children: [
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 96,
                child: IgnorePointer(
                  child: CustomPaint(painter: _WavePainter()),
                ),
              ),
              Padding(padding: padding, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  const _WavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    final back = Path()
      ..moveTo(0, h * 0.55)
      ..cubicTo(w * 0.22, h * 0.10, w * 0.42, h * 0.95, w * 0.68, h * 0.48)
      ..cubicTo(w * 0.84, h * 0.20, w * 0.94, h * 0.30, w, h * 0.22)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      back,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Neon.violet.withValues(alpha: 0.30),
            Neon.pink.withValues(alpha: 0.42),
          ],
        ).createShader(rect),
    );

    final front = Path()
      ..moveTo(0, h * 0.78)
      ..cubicTo(w * 0.28, h * 0.45, w * 0.50, h * 1.05, w * 0.78, h * 0.62)
      ..cubicTo(w * 0.90, h * 0.46, w * 0.96, h * 0.55, w, h * 0.50)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawPath(
      front,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFF3B2FD0).withValues(alpha: 0.45),
            const Color(0xFFB04BFF).withValues(alpha: 0.55),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => false;
}

/// Encabezado: ícono en cuadro redondeado con brillo, título y subtítulo.
class AuthHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? icon;

  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Container(
          width: 84,
          height: 84,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              colors: [Color(0xFF2B2380), Color(0xFF191255)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Neon.violet.withValues(alpha: 0.85),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Neon.glowPink.withValues(alpha: 0.45),
                blurRadius: 26,
              ),
            ],
          ),
          child: icon ?? const QueueGoLogo(height: 54),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';

/// Envuelve cualquier widget: al presionarlo aparece un aro neón de colores
/// girando alrededor, y desaparece al soltar.
class NeonPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final bool enabled;

  const NeonPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.radius = 16,
    this.enabled = true,
  });

  @override
  State<NeonPressable> createState() => _NeonPressableState();
}

class _NeonPressableState extends State<NeonPressable>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 160),
    reverseDuration: const Duration(milliseconds: 450),
  );

  bool _down = false;

  bool get _active => widget.enabled && widget.onTap != null;

  void _press() {
    if (!_active) return;
    setState(() => _down = true);
    _spin.repeat();
    _fade.forward();
  }

  void _release() {
    if (!_down) return;
    setState(() => _down = false);
    _fade.reverse().whenComplete(() {
      if (!_down && mounted) _spin.stop();
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _press(),
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: _active ? widget.onTap : null,
      child: Stack(
        clipBehavior: Clip.none,
        // passthrough: el hijo recibe las mismas restricciones del padre, así
        // los mosaicos ocupan todo el ancho de su celda.
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: Listenable.merge([_spin, _fade]),
                builder: (context, _) {
                  if (_fade.value == 0) return const SizedBox.shrink();
                  return Opacity(
                    opacity: _fade.value,
                    child: CustomPaint(
                      painter: _RingPainter(_spin.value, widget.radius),
                    ),
                  );
                },
              ),
            ),
          ),
          AnimatedScale(
            scale: _down ? 0.97 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double turn;
  final double radius;

  const _RingPainter(this.turn, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    final shader = SweepGradient(
      colors: Neon.ring,
      transform: GradientRotation(turn * 2 * math.pi),
    ).createShader(rect.inflate(10));

    // Halo difuso
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
    );

    // Línea nítida
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.turn != turn || old.radius != radius;
}

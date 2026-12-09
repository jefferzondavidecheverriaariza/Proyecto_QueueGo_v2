import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/queuego_logo.dart';

/// Mini inicio animado: el logo aparece con un aro neón que gira.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;

  const SplashScreen({super.key, required this.onDone});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackdrop(
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;

              final logoIn = Curves.easeOutBack.transform(_unit(t / 0.45));
              final textIn = Curves.easeOut.transform(_unit((t - 0.35) / 0.35));
              final barIn = _unit((t - 0.1) / 0.9);
              final logoOpacity = _unit(logoIn);

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: logoOpacity,
                          child: CustomPaint(
                            size: const Size(200, 200),
                            painter: _OrbitPainter(t * 3),
                          ),
                        ),
                        Transform.scale(
                          scale: 0.6 + 0.4 * logoIn,
                          child: Opacity(
                            opacity: logoOpacity,
                            child: const QueueGoLogo(height: 108),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: textIn,
                    child: Transform.translate(
                      offset: Offset(0, 14 * (1 - textIn)),
                      child: Column(
                        children: [
                          ShaderMask(
                            shaderCallback: (rect) => const LinearGradient(
                              colors: [Neon.violet, Neon.cyan, Neon.pink],
                            ).createShader(rect),
                            child: Text(
                              'QueueGo',
                              style: theme.textTheme.displaySmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Domicilios · Compras · Servicios',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  SizedBox(
                    width: 140,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: barIn,
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        valueColor: const AlwaysStoppedAnimation(Neon.cyan),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Limita un valor al rango 0..1.
double _unit(double v) => v < 0 ? 0.0 : (v > 1 ? 1.0 : v);

class _OrbitPainter extends CustomPainter {
  final double turns;

  const _OrbitPainter(this.turns);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final shader = SweepGradient(
      colors: Neon.ring,
      transform: GradientRotation(turns * 2 * math.pi),
    ).createShader(rect);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.turns != turns;
}

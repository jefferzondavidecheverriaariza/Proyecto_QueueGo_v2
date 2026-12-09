import 'package:flutter/material.dart';

import '../../core/theme/neon_palette.dart';
import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/neon/neon_button.dart';

class _Slide {
  final IconData icon;
  final String title;
  final String text;
  final Color color;

  const _Slide(this.icon, this.title, this.text, this.color);
}

/// Presentación de 3 pantallas que se muestra la primera vez.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;

  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  static const List<_Slide> _slides = [
    _Slide(
      Icons.local_shipping_rounded,
      'Domicilios y servicios\nen un toque',
      'Recoger y entregar, pago de facturas, consignaciones y compras. Todo desde un solo lugar.',
      Neon.violet,
    ),
    _Slide(
      Icons.bolt_rounded,
      'Asignación automática',
      'Tú pides, nosotros asignamos al repartidor más cercano y disponible. Sin esperas ni llamadas.',
      Neon.cyan,
    ),
    _Slide(
      Icons.shield_moon_rounded,
      'Seguimiento y entrega segura',
      'Mira el estado en el mapa y confirma la entrega con un código y una foto de evidencia.',
      Neon.pink,
    ),
  ];

  final PageController _pages = PageController();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat(reverse: true);

  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    _float.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _slides.length - 1) {
      widget.onDone();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = _index == _slides.length - 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: last ? 0 : 1,
                  child: TextButton(
                    onPressed: last ? null : widget.onDone,
                    child: const Text('Omitir'),
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final slide = _slides[i];

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: _float,
                            builder: (context, child) => Transform.translate(
                              offset: Offset(0, -10 * _float.value),
                              child: child,
                            ),
                            child: Container(
                              width: 190,
                              height: 190,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    slide.color.withValues(alpha: 0.95),
                                    slide.color.withValues(alpha: 0.35),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: slide.color.withValues(alpha: 0.55),
                                    blurRadius: 60,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: Icon(
                                slide.icon,
                                size: 92,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(height: 44),
                          Text(
                            slide.title,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            slide.text,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 28 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: i == _index
                            ? _slides[_index].color
                            : theme.colorScheme.outlineVariant,
                        boxShadow: i == _index
                            ? [
                                BoxShadow(
                                  color: _slides[_index].color.withValues(
                                    alpha: 0.7,
                                  ),
                                  blurRadius: 10,
                                ),
                              ]
                            : null,
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                child: NeonButton(
                  onPressed: _next,
                  child: Text(last ? 'Comenzar' : 'Siguiente'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

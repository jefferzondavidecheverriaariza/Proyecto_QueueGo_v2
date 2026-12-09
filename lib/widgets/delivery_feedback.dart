import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/neon_palette.dart';

class DeliveryMotionBanner extends StatefulWidget {
  final String title;
  final String message;

  const DeliveryMotionBanner({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  State<DeliveryMotionBanner> createState() => _DeliveryMotionBannerState();
}

class _DeliveryMotionBannerState extends State<DeliveryMotionBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            Neon.violet.withValues(alpha: 0.30),
            Neon.cyan.withValues(alpha: 0.16),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Neon.violet.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 104,
            height: 48,
            child: LayoutBuilder(
              builder: (context, constraints) => Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 7,
                    child: Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: Neon.cyan.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _controller,
                    child: const Icon(
                      Icons.two_wheeler_rounded,
                      color: Neon.cyan,
                      size: 30,
                    ),
                    builder: (context, child) => Positioned(
                      left: (constraints.maxWidth - 30) * _controller.value,
                      bottom: 10,
                      child: child!,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum RequestSubmissionStage { sending, confirmed, searching, assigned }

class RequestProgressDialog extends StatefulWidget {
  final ValueListenable<RequestSubmissionStage> stage;

  const RequestProgressDialog({super.key, required this.stage});

  @override
  State<RequestProgressDialog> createState() => _RequestProgressDialogState();
}

class _RequestProgressDialogState extends State<RequestProgressDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      child: Dialog.fullscreen(
        backgroundColor: theme.colorScheme.surface,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Neon.violet.withValues(alpha: 0.16),
                theme.colorScheme.surface,
                Neon.cyan.withValues(alpha: 0.10),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: ValueListenableBuilder<RequestSubmissionStage>(
                    valueListenable: widget.stage,
                    builder: (context, stage, _) {
                      final isConfirmed =
                          stage == RequestSubmissionStage.confirmed;
                      final progress = switch (stage) {
                        RequestSubmissionStage.sending => null,
                        RequestSubmissionStage.confirmed => 0.48,
                        RequestSubmissionStage.searching => 0.76,
                        RequestSubmissionStage.assigned => 0.95,
                      };
                      final title = switch (stage) {
                        RequestSubmissionStage.sending =>
                          'Enviando tu solicitud',
                        RequestSubmissionStage.confirmed =>
                          '¡Solicitud enviada!',
                        RequestSubmissionStage.searching =>
                          'Buscando repartidor',
                        RequestSubmissionStage.assigned =>
                          '¡Repartidor asignado!',
                      };
                      final message = switch (stage) {
                        RequestSubmissionStage.sending =>
                          'Estamos registrando tu pedido.',
                        RequestSubmissionStage.confirmed =>
                          'Tu solicitud fue creada correctamente.',
                        RequestSubmissionStage.searching =>
                          'Buscamos un repartidor disponible cerca de ti.',
                        RequestSubmissionStage.assigned =>
                          'Ya encontramos un repartidor. Abriendo el seguimiento.',
                      };

                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 128,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 350),
                              transitionBuilder: (child, animation) =>
                                  ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                              child: isConfirmed
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      key: ValueKey('request-confirmed'),
                                      color: Neon.lime,
                                      size: 96,
                                    )
                                  : _RequestScooter(
                                      key: const ValueKey('request-scooter'),
                                      controller: _controller,
                                    ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Text(
                              title,
                              key: ValueKey(title),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            child: Text(
                              message,
                              key: ValueKey(message),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 7,
                              color: Neon.violet,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RequestScooter extends StatelessWidget {
  final Animation<double> controller;

  const _RequestScooter({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          alignment: Alignment.bottomLeft,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 22,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < 12; i++)
                    Container(
                      width: 10,
                      height: 3,
                      decoration: BoxDecoration(
                        color: Neon.cyan.withValues(alpha: 0.42),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
            ),
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) => Positioned(
                left: (constraints.maxWidth - 44) * controller.value,
                bottom: 28,
                child: const Icon(
                  Icons.two_wheeler_rounded,
                  color: Neon.cyan,
                  size: 44,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showDeliverySuccessDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.4, end: 1),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Neon.lime.withValues(alpha: 0.18),
                border: Border.all(color: Neon.lime, width: 2),
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Neon.lime,
                size: 48,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '¡Entrega confirmada!',
            textAlign: TextAlign.center,
            style: Theme.of(
              dialogContext,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 6),
          Text(
            'El servicio quedó completado correctamente.',
            textAlign: TextAlign.center,
            style: Theme.of(dialogContext).textTheme.bodyMedium,
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Listo'),
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../models/courier_dashboard.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// Pase diario: pago del repartidor a QueueGo (mecanismo interno de la
/// plataforma; no es seguridad social ni un concepto laboral).
/// El repartidor REPORTA el pago y Central lo VERIFICA.
class CourierPassScreen extends StatefulWidget {
  final ValueNotifier<CourierDashboardData?> data;

  const CourierPassScreen({super.key, required this.data});

  @override
  State<CourierPassScreen> createState() => _CourierPassScreenState();
}

class _CourierPassScreenState extends State<CourierPassScreen> {
  final _courier = ServiceLocator.courier;
  final _formKey = GlobalKey<FormState>();
  final _reference = TextEditingController();

  bool _saving = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<void> _report() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _courier.reportPassPayment(_reference.text);
      widget.data.value = await _courier.dashboard();

      if (!mounted) return;
      AppFeedback.success(
        context,
        'Pago reportado. Central lo verificará para activar tu pase.',
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pase diario')),
      body: ValueListenableBuilder<CourierDashboardData?>(
        valueListenable: widget.data,
        builder: (context, data, _) {
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text('Valor del pase', style: theme.textTheme.bodyMedium),
                    Text(
                      Formatters.cop(data.passAmount),
                      style: theme.textTheme.displaySmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 6),
                    Chip(
                      avatar: Icon(
                        data.passPaid
                            ? Icons.check_circle
                            : Icons.hourglass_top_rounded,
                        size: 18,
                      ),
                      label: Text(
                        data.passPaid
                            ? 'Pagado'
                            : data.passReported
                                ? 'Pago reportado · en verificación'
                                : 'Pendiente',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'El pase es diario y vence a las 8:00 a. m. Debe estar pagado '
                'para que el sistema te asigne servicios.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (!data.passPaid) ...[
                Text(
                  'Realiza el pago a QueueGo con el método que Central te indique '
                  'e ingresa la referencia del comprobante.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                Form(
                  key: _formKey,
                  child: TextFormField(
                    controller: _reference,
                    decoration: const InputDecoration(
                      labelText: 'Referencia del pago',
                      prefixIcon: Icon(Icons.receipt_long_outlined),
                    ),
                    validator: (v) {
                      final base = Validators.required(v, 'La referencia');
                      if (base != null) return base;
                      return v!.trim().length < 4
                          ? 'La referencia es muy corta.'
                          : null;
                    },
                  ),
                ),
                const SizedBox(height: 16),
                NeonButton(
                  onPressed: _saving ? null : _report,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Reportar pago'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

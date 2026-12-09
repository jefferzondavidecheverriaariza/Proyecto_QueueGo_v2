import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/payment_method.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/neon_button.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  final _facade = ServiceLocator.facade;

  List<PaymentMethod> _items = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final items = await _facade.paymentMethods();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _edit([PaymentMethod? method]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PaymentForm(method: method, isFirst: _items.isEmpty),
    );

    if (saved == true) {
      if (mounted) AppFeedback.success(context, 'Método de pago guardado.');
      _load();
    }
  }

  Future<void> _delete(PaymentMethod method) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Eliminar método de pago',
      message: '¿Eliminar "${method.label}"?',
      confirmLabel: 'Eliminar',
    );

    if (!ok) return;

    try {
      await _facade.deletePaymentMethod(method.id);
      _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _makeDefault(PaymentMethod method) async {
    try {
      await _facade.setDefaultPaymentMethod(method.id);
      _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Métodos de pago')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Agregar'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'No pudimos cargar tus métodos de pago',
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Reintentar'),
                  ),
                )
              : _items.isEmpty
                  ? const EmptyState(
                      icon: Icons.payments_outlined,
                      title: 'Aún no tienes métodos de pago',
                      message:
                          'Guarda tu preferido para que se seleccione solo al pedir un servicio.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: _items.length,
                      itemBuilder: (context, i) {
                        final m = _items[i];
                        final subtitle = [
                          PaymentKinds.label(m.kind),
                          if (m.provider != null && m.provider!.isNotEmpty)
                            m.provider!,
                          if (m.isDefault) 'Principal',
                        ].join(' · ');

                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: ListTile(
                            leading: Icon(
                              m.kind == PaymentKinds.qr
                                  ? Icons.qr_code_2_rounded
                                  : Icons.payments_outlined,
                            ),
                            title: Text(m.label),
                            subtitle: Text(subtitle),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') _edit(m);
                                if (value == 'default') _makeDefault(m);
                                if (value == 'delete') _delete(m);
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Editar'),
                                ),
                                if (!m.isDefault)
                                  const PopupMenuItem(
                                    value: 'default',
                                    child: Text('Hacer principal'),
                                  ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Eliminar'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}

class _PaymentForm extends StatefulWidget {
  final PaymentMethod? method;
  final bool isFirst;

  const _PaymentForm({required this.method, required this.isFirst});

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _label;
  late String _kind;
  late String _provider;
  late bool _default;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.method;

    _label = TextEditingController(text: m?.label ?? '');
    _kind = m?.kind ?? PaymentKinds.efectivo;
    _provider = QrProviders.all.contains(m?.provider)
        ? m!.provider!
        : QrProviders.all.first;
    _default = m?.isDefault ?? widget.isFirst;
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _facade.savePaymentMethod(
        id: widget.method?.id,
        kind: _kind,
        label: _label.text,
        provider: _kind == PaymentKinds.qr ? _provider : null,
        makeDefault: _default,
      );

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.method == null
                    ? 'Nuevo método de pago'
                    : 'Editar método de pago',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: PaymentKinds.efectivo,
                    icon: Icon(Icons.payments_outlined),
                    label: Text('Efectivo'),
                  ),
                  ButtonSegment(
                    value: PaymentKinds.qr,
                    icon: Icon(Icons.qr_code_2_rounded),
                    label: Text('QR'),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (value) =>
                    setState(() => _kind = value.first),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _label,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  hintText: 'Ej: Mi Nequi',
                ),
                validator: (v) => Validators.required(v, 'El nombre'),
              ),
              if (_kind == PaymentKinds.qr) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _provider,
                  decoration:
                      const InputDecoration(labelText: 'Billetera o banco'),
                  items: [
                    for (final p in QrProviders.all)
                      DropdownMenuItem(value: p, child: Text(p)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _provider = value);
                  },
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Método principal'),
                value: _default,
                onChanged: (v) => setState(() => _default = v),
              ),
              const SizedBox(height: 8),
              NeonButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Guardar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

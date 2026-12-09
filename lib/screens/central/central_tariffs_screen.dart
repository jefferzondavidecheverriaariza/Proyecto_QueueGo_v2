import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/delivery_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/neon_button.dart';

/// Configuración de tarifas y servicios (Central).
class CentralTariffsScreen extends StatefulWidget {
  const CentralTariffsScreen({super.key});

  @override
  State<CentralTariffsScreen> createState() => _CentralTariffsScreenState();
}

class _CentralTariffsScreenState extends State<CentralTariffsScreen> {
  final _central = ServiceLocator.central;

  List<DeliveryService> _items = [];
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
      final items = await _central.deliveryServices();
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

  Future<void> _edit(DeliveryService service) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => _TariffEditPage(service: service)),
    );

    if (saved == true) {
      if (mounted) AppFeedback.success(context, 'Servicio actualizado.');
      _load();
    }
  }

  Future<void> _add() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const _TariffEditPage()),
    );

    if (saved == true) {
      if (mounted) AppFeedback.success(context, 'Servicio agregado.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Tarifas y servicios')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading ? null : _add,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Agregar servicio'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No pudimos cargar los servicios',
              action: FilledButton(
                onPressed: _load,
                child: const Text('Reintentar'),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final s = _items[i];
                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                  child: ListTile(
                    title: Text(s.name),
                    subtitle: Text(
                      'Base ${Formatters.cop(s.basePrice)}'
                      '${s.pricePerKm > 0 ? ' · ${Formatters.cop(s.pricePerKm)}/km' : ''}'
                      '${s.includedMinutes > 0 ? '\nIncluye ${s.includedMinutes} min · +${Formatters.cop(s.extraIntervalPrice)} cada ${s.extraIntervalMinutes} min' : ''}'
                      '\n${s.isActive ? 'Activo' : 'Inactivo'}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _edit(s),
                  ),
                );
              },
            ),
    );
  }
}

class _TariffEditPage extends StatelessWidget {
  final DeliveryService? service;

  const _TariffEditPage({this.service});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(service?.name ?? 'Agregar servicio')),
      body: SafeArea(
        child: SingleChildScrollView(child: _TariffForm(service: service)),
      ),
    );
  }
}

class _TariffForm extends StatefulWidget {
  final DeliveryService? service;

  const _TariffForm({required this.service});

  @override
  State<_TariffForm> createState() => _TariffFormState();
}

class _TariffFormState extends State<_TariffForm> {
  final _central = ServiceLocator.central;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _base;
  late final TextEditingController _perKm;
  late final TextEditingController _included;
  late final TextEditingController _interval;
  late final TextEditingController _extra;
  late bool _active;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = widget.service;

    _name = TextEditingController(text: s?.name ?? '');
    _description = TextEditingController(text: s?.description ?? '');
    _base = TextEditingController(text: (s?.basePrice ?? 0).round().toString());
    _perKm = TextEditingController(
      text: (s?.pricePerKm ?? 0).round().toString(),
    );
    _included = TextEditingController(
      text: (s?.includedMinutes ?? 0).toString(),
    );
    _interval = TextEditingController(
      text: (s?.extraIntervalMinutes ?? 0).toString(),
    );
    _extra = TextEditingController(
      text: (s?.extraIntervalPrice ?? 0).round().toString(),
    );
    _active = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _base.dispose();
    _perKm.dispose();
    _included.dispose();
    _interval.dispose();
    _extra.dispose();
    super.dispose();
  }

  String? _number(String? v) {
    final value = double.tryParse((v ?? '').trim());
    if (value == null || value < 0) return 'Ingresa un número válido.';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      final service = widget.service;
      if (service == null) {
        await _central.createDeliveryService(
          name: _name.text.trim(),
          description: _description.text.trim(),
          basePrice: double.parse(_base.text.trim()),
          pricePerKm: double.parse(_perKm.text.trim()),
          includedMinutes: double.parse(_included.text.trim()).round(),
          extraIntervalMinutes: double.parse(_interval.text.trim()).round(),
          extraIntervalPrice: double.parse(_extra.text.trim()),
          isActive: _active,
        );
      } else {
        await _central.updateDeliveryService(
          id: service.id,
          name: _name.text.trim(),
          basePrice: double.parse(_base.text.trim()),
          pricePerKm: double.parse(_perKm.text.trim()),
          includedMinutes: double.parse(_included.text.trim()).round(),
          extraIntervalMinutes: double.parse(_interval.text.trim()).round(),
          extraIntervalPrice: double.parse(_extra.text.trim()),
          isActive: _active,
        );
      }

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    String? Function(String?)? validator,
    bool numeric = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: numeric ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(labelText: label),
        validator: validator ?? (numeric ? _number : null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                _name,
                'Nombre',
                numeric: false,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El nombre es obligatorio.'
                    : null,
              ),
              if (widget.service == null)
                _field(_description, 'Descripción (opcional)', numeric: false),
              _field(_base, 'Tarifa base (COP)'),
              _field(_perKm, 'Valor por km (COP, 0 si no aplica)'),
              _field(_included, 'Minutos incluidos (0 si no aplica)'),
              _field(_interval, 'Intervalo adicional (minutos)'),
              _field(_extra, 'Valor por intervalo adicional (COP)'),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Servicio activo'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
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

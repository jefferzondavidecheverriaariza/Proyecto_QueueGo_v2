import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/customer_address.dart';
import '../../services/location_service.dart';
import '../../widgets/address_search_field.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/neon_button.dart';

class AddressesScreen extends StatefulWidget {
  const AddressesScreen({super.key});

  @override
  State<AddressesScreen> createState() => _AddressesScreenState();
}

class _AddressesScreenState extends State<AddressesScreen> {
  final _facade = ServiceLocator.facade;

  List<CustomerAddress> _items = [];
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
      final items = await _facade.addresses();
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

  Future<void> _edit([CustomerAddress? address]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddressForm(address: address, isFirst: _items.isEmpty),
    );

    if (saved == true) {
      if (mounted) AppFeedback.success(context, 'Dirección guardada.');
      _load();
    }
  }

  Future<void> _delete(CustomerAddress address) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Eliminar dirección',
      message: '¿Eliminar "${address.label}"?',
      confirmLabel: 'Eliminar',
    );

    if (!ok) return;

    try {
      await _facade.deleteAddress(address.id);
      _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _makeDefault(CustomerAddress address) async {
    try {
      await _facade.setDefaultAddress(address.id);
      _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Direcciones')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Agregar'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'No pudimos cargar tus direcciones',
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Reintentar'),
                  ),
                )
              : _items.isEmpty
                  ? const EmptyState(
                      icon: Icons.place_outlined,
                      title: 'Aún no tienes direcciones',
                      message: 'Guarda tu casa, trabajo u otros lugares.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: _items.length,
                      itemBuilder: (context, i) {
                        final a = _items[i];
                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: Theme.of(context)
                                  .colorScheme
                                  .outlineVariant,
                            ),
                          ),
                          child: ListTile(
                            leading: Icon(
                              a.isDefault
                                  ? Icons.star_rounded
                                  : Icons.place_outlined,
                            ),
                            title: Text(a.label),
                            subtitle: Text(
                              a.isDefault
                                  ? '${a.address}\nPrincipal'
                                  : a.address,
                            ),
                            isThreeLine: a.isDefault,
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') _edit(a);
                                if (value == 'default') _makeDefault(a);
                                if (value == 'delete') _delete(a);
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Editar'),
                                ),
                                if (!a.isDefault)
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

class _AddressForm extends StatefulWidget {
  final CustomerAddress? address;
  final bool isFirst;

  const _AddressForm({required this.address, required this.isFirst});

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _label;
  late final TextEditingController _address;
  late bool _default;
  GeoPoint? _point;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _label = TextEditingController(text: widget.address?.label ?? '');
    _address = TextEditingController(text: widget.address?.address ?? '');
    _default = widget.address?.isDefault ?? widget.isFirst;

    final current = widget.address;
    if (current != null) {
      _point = GeoPoint(current.latitude, current.longitude);
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _facade.saveAddress(
        id: widget.address?.id,
        label: _label.text,
        address: _address.text,
        makeDefault: _default,
        point: _point,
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
                widget.address == null ? 'Nueva dirección' : 'Editar dirección',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _label,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre (Casa, Trabajo...)',
                ),
                validator: (v) => Validators.required(v, 'El nombre'),
              ),
              const SizedBox(height: 14),
              AddressSearchField(
                controller: _address,
                label: 'Dirección',
                point: _point,
                onPointChanged: (p) => setState(() => _point = p),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dirección principal'),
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

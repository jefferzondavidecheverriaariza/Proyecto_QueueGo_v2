import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../models/central_company_settings.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/neon_button.dart';

class CentralCompanySettingsScreen extends StatefulWidget {
  const CentralCompanySettingsScreen({super.key});

  @override
  State<CentralCompanySettingsScreen> createState() =>
      _CentralCompanySettingsScreenState();
}

class _CentralCompanySettingsScreenState
    extends State<CentralCompanySettingsScreen> {
  final _central = ServiceLocator.central;
  final _formKey = GlobalKey<FormState>();
  final _legalName = TextEditingController();
  final _nit = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _signerName = TextEditingController();
  final _signerTitle = TextEditingController();

  bool _loading = true;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _legalName.dispose();
    _nit.dispose();
    _address.dispose();
    _city.dispose();
    _phone.dispose();
    _email.dispose();
    _signerName.dispose();
    _signerTitle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final settings = await _central.companySettings();
      if (!mounted) return;
      _legalName.text = settings.legalName;
      _nit.text = settings.nit;
      _address.text = settings.address;
      _city.text = settings.city;
      _phone.text = settings.phone;
      _email.text = settings.email;
      _signerName.text = settings.signerName;
      _signerTitle.text = settings.signerTitle;
      setState(() => _loading = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
      AppFeedback.error(context, e);
    }
  }

  String? _required(String? value) =>
      (value ?? '').trim().isEmpty ? 'Este campo es obligatorio.' : null;

  String? _emailValidator(String? value) {
    final email = (value ?? '').trim();
    if (email.isNotEmpty && !email.contains('@')) {
      return 'Ingresa un correo válido.';
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await _central.updateCompanySettings(
        CentralCompanySettings(
          legalName: _legalName.text.trim(),
          nit: _nit.text.trim(),
          address: _address.text.trim(),
          city: _city.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          signerName: _signerName.text.trim(),
          signerTitle: _signerTitle.text.trim(),
        ),
      );
      if (!mounted) return;
      AppFeedback.success(context, 'Datos de la Central guardados.');
      Navigator.pop(context, true);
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
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Datos de la Central')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'No pudimos cargar los datos de la Central',
              action: FilledButton(
                onPressed: _load,
                child: const Text('Reintentar'),
              ),
            )
          : SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  children: [
                    Text(
                      'Estos datos aparecerán en las constancias de servicios.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 18),
                    _field(_legalName, 'Razón social', validator: _required),
                    _field(_nit, 'NIT', validator: _required),
                    _field(_address, 'Dirección de la empresa'),
                    _field(_city, 'Ciudad', validator: _required),
                    _field(
                      _phone,
                      'Teléfono de contacto',
                      keyboardType: TextInputType.phone,
                    ),
                    _field(
                      _email,
                      'Correo de contacto',
                      keyboardType: TextInputType.emailAddress,
                      validator: _emailValidator,
                    ),
                    const Divider(height: 28),
                    Text(
                      'Firma de constancias',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _field(_signerName, 'Nombre de quien firma'),
                    _field(_signerTitle, 'Cargo de quien firma'),
                    const SizedBox(height: 8),
                    NeonButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text('Guardar datos'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

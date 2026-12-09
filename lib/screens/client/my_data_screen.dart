import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/profile.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// Edita solo los campos permitidos. El correo, el rol y el estado de la
/// cuenta no se pueden cambiar desde aquí (y la BD también lo impide).
class MyDataScreen extends StatefulWidget {
  final Profile? profile;

  const MyDataScreen({super.key, required this.profile});

  @override
  State<MyDataScreen> createState() => _MyDataScreenState();
}

class _MyDataScreenState extends State<MyDataScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _document;
  late final TextEditingController _phone;
  late String _documentType;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;

    _name = TextEditingController(text: p?.fullName ?? '');
    _document = TextEditingController(text: p?.documentNumber ?? '');
    _phone = TextEditingController(text: p?.phone ?? '');

    final type = p?.documentType;
    _documentType =
        type != null && DocumentTypes.person.contains(type) ? type : 'CC';
  }

  @override
  void dispose() {
    _name.dispose();
    _document.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _facade.updateProfile(
        fullName: _name.text,
        documentType: _documentType,
        documentNumber: _document.text,
        phone: _phone.text,
      );

      if (!mounted) return;
      AppFeedback.success(context, 'Datos actualizados.');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis datos')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      decoration:
                          const InputDecoration(labelText: 'Nombre completo'),
                      validator: (v) => Validators.required(v, 'El nombre'),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: DropdownButtonFormField<String>(
                            initialValue: _documentType,
                            decoration:
                                const InputDecoration(labelText: 'Tipo'),
                            items: [
                              for (final type in DocumentTypes.person)
                                DropdownMenuItem(
                                  value: type,
                                  child: Text(type),
                                ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _documentType = value);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _document,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Número de documento',
                            ),
                            validator: Validators.documentNumber,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Teléfono'),
                      validator: Validators.phone,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      initialValue: widget.profile?.email ?? '',
                      enabled: false,
                      decoration: const InputDecoration(
                        labelText: 'Correo electrónico',
                        helperText: 'El correo no se puede modificar.',
                      ),
                    ),
                    const SizedBox(height: 24),
                    NeonButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : const Text('Guardar cambios'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

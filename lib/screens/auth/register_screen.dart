import 'package:flutter/material.dart';

import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/neon/auth_card.dart';
import '../../core/theme/neon_palette.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// Registro público: cliente o negocio. Los repartidores reciben invitación de Central.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _document = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  // Negocio
  final _businessName = TextEditingController();
  final _legalName = TextEditingController();
  final _nit = TextEditingController();
  final _businessAddress = TextEditingController();

  String _role = Roles.cliente;
  String _documentType = DocumentTypes.person.first;
  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _document.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _businessName.dispose();
    _legalName.dispose();
    _nit.dispose();
    _businessAddress.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final extra = <String, String>{};

      if (_role == Roles.negocio) {
        extra['business_commercial_name'] = _businessName.text.trim();
        extra['business_legal_name'] = _legalName.text.trim().isEmpty
            ? _businessName.text.trim()
            : _legalName.text.trim();
        extra['business_nit'] = _nit.text.trim();
        extra['business_address'] = _businessAddress.text.trim();
      }

      final signedIn = await _facade.register(
        role: _role,
        extra: extra,
        fullName: _name.text,
        documentType: _documentType,
        documentNumber: _document.text,
        phone: _phone.text,
        email: _email.text,
        password: _password.text,
      );

      if (!mounted) return;

      if (signedIn) {
        // AuthGate muestra el panel; se cierra el registro.
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Revisa tu correo'),
            content: Text(
              _role == Roles.cliente
                  ? 'Te enviamos un enlace para confirmar tu cuenta. '
                        'Después podrás iniciar sesión.'
                  : 'Te enviamos un enlace para confirmar tu correo. Después '
                        'podrás iniciar sesión; tu cuenta quedará pendiente '
                        'hasta que Central la apruebe.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );

        if (mounted) Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Crear cuenta')),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AuthCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AuthHeader(
                          icon: Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 40,
                            color: Neon.pink,
                          ),
                          title: 'Crea tu cuenta',
                          subtitle: 'Únete a QueueGo en unos pasos',
                        ),
                        const SizedBox(height: 20),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: Roles.cliente,
                              icon: Icon(Icons.person_outline),
                              label: Text('Cliente'),
                            ),
                            ButtonSegment(
                              value: Roles.negocio,
                              icon: Icon(Icons.storefront_outlined),
                              label: Text('Negocio'),
                            ),
                          ],
                          selected: {_role},
                          onSelectionChanged: (v) =>
                              setState(() => _role = v.first),
                        ),
                        if (_role != Roles.cliente) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Tu cuenta será revisada por Central antes de activarse.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 18),
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Nombre completo',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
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
                                decoration: const InputDecoration(
                                  labelText: 'Tipo',
                                ),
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
                                textInputAction: TextInputAction.next,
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
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Teléfono',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          validator: Validators.phone,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                          validator: Validators.email,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            helperText:
                                'Mínimo 8 caracteres, con letras y números',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: Validators.password,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _confirm,
                          obscureText: _obscure,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Confirmar contraseña',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: Validators.confirmPassword(
                            () => _password.text,
                          ),
                        ),
                        if (_role == Roles.negocio) ...[
                          const SizedBox(height: 22),
                          Text(
                            'Datos del negocio',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _businessName,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Nombre del negocio',
                              prefixIcon: Icon(Icons.storefront_outlined),
                            ),
                            validator: (v) =>
                                Validators.required(v, 'El nombre del negocio'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _legalName,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Razón social (opcional)',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nit,
                            decoration: const InputDecoration(
                              labelText: 'NIT (opcional)',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _businessAddress,
                            decoration: const InputDecoration(
                              labelText: 'Dirección del negocio',
                              prefixIcon: Icon(Icons.place_outlined),
                            ),
                            validator: (v) =>
                                Validators.required(v, 'La dirección'),
                          ),
                        ],
                        const SizedBox(height: 24),
                        NeonButton(
                          onPressed: _loading ? null : _register,
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text('Crear cuenta'),
                        ),
                      ],
                    ),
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

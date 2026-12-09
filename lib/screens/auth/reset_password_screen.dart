import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/validators.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/neon/auth_card.dart';
import '../../widgets/neon/neon_button.dart';

/// Se muestra al abrir el enlace de recuperación enviado por Supabase.
class ResetPasswordScreen extends StatefulWidget {
  final VoidCallback onFinished;

  const ResetPasswordScreen({super.key, required this.onFinished});

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await _facade.updatePassword(_password.text);

      // Se cierra la sesión temporal para que inicie sesión con la nueva clave.
      await _facade.signOut();

      if (!mounted) return;
      AppFeedback.success(
        context,
        'Contraseña actualizada. Inicia sesión con la nueva.',
      );
      widget.onFinished();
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
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: AuthCard(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        const AuthHeader(
                          icon: Icon(
                            Icons.password_rounded,
                            size: 42,
                            color: Neon.pink,
                          ),
                          title: 'Nueva contraseña',
                          subtitle: 'Crea una contraseña nueva para tu cuenta.',
                        ),
                        const SizedBox(height: 22),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          decoration: InputDecoration(
                            hintText: 'Nueva contraseña',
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
                          decoration: const InputDecoration(
                            hintText: 'Confirmar contraseña',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator:
                              Validators.confirmPassword(() => _password.text),
                        ),
                        const SizedBox(height: 18),
                        NeonButton(
                          onPressed: _loading ? null : _save,
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Text('Guardar contraseña'),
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

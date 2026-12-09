import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/validators.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/neon/auth_card.dart';
import '../../widgets/neon/neon_button.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();

  bool _loading = false;
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await _facade.sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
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
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Recuperar contraseña'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: AuthCard(
                  child: _sent
                      ? Column(
                          children: [
                            const AuthHeader(
                              icon: Icon(
                                Icons.mark_email_read_outlined,
                                size: 42,
                                color: Neon.pink,
                              ),
                              title: 'Revisa tu correo',
                              subtitle:
                                  'Si el correo está registrado, recibirás un enlace para crear una nueva contraseña. Ábrelo desde este teléfono.',
                            ),
                            const SizedBox(height: 24),
                            NeonButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Volver a iniciar sesión'),
                            ),
                          ],
                        )
                      : Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              const AuthHeader(
                                icon: Icon(
                                  Icons.lock_reset_rounded,
                                  size: 42,
                                  color: Neon.pink,
                                ),
                                title: '¿Olvidaste tu contraseña?',
                                subtitle:
                                    'Escribe tu correo y te enviaremos un enlace para restablecerla.',
                              ),
                              const SizedBox(height: 22),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                decoration: const InputDecoration(
                                  hintText: 'Correo electrónico',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: Validators.email,
                              ),
                              const SizedBox(height: 18),
                              NeonButton(
                                onPressed: _loading ? null : _send,
                                child: _loading
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                        ),
                                      )
                                    : const Text('Enviar enlace'),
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

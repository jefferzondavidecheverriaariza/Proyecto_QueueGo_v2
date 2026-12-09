import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/validators.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/app_backdrop.dart';
import '../../widgets/neon/auth_card.dart';
import '../../widgets/neon/neon_button.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _rememberKey = 'remember_email';

  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _remember = false;
  bool _loading = false;
  bool _googleLoading = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// "Recordarme": guarda solo el correo (nunca la contraseña).
  Future<void> _loadRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_rememberKey);

      if (saved != null && saved.isNotEmpty && mounted) {
        setState(() {
          _email.text = saved;
          _remember = true;
        });
      }
    } catch (_) {
      // Si no se puede leer, el campo queda vacío.
    }
  }

  Future<void> _saveRemembered() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      if (_remember) {
        await prefs.setString(_rememberKey, _email.text.trim());
      } else {
        await prefs.remove(_rememberKey);
      }
    } catch (_) {
      // No bloquea el inicio de sesión.
    }
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      await _facade.signIn(_email.text, _password.text);
      await _saveRemembered();
      // AuthGate detecta la sesión y muestra el panel del rol.
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _google() async {
    setState(() => _googleLoading = true);

    try {
      await _facade.signInWithGoogle();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _loading || _googleLoading;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AppBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 400),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AuthCard(
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  children: [
                                    const AuthHeader(
                                      title: 'Inicia sesión',
                                      subtitle: 'Accede a tu cuenta QueueGo',
                                    ),
                                    const SizedBox(height: 22),
                                    TextFormField(
                                      controller: _email,
                                      keyboardType: TextInputType.emailAddress,
                                      autofillHints: const [AutofillHints.email],
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        hintText: 'Correo electrónico',
                                        prefixIcon: Icon(Icons.mail_outline),
                                      ),
                                      validator: Validators.email,
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _password,
                                      obscureText: _obscure,
                                      autofillHints: const [
                                        AutofillHints.password,
                                      ],
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) =>
                                          busy ? null : _signIn(),
                                      decoration: InputDecoration(
                                        hintText: 'Contraseña',
                                        prefixIcon:
                                            const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          tooltip:
                                              _obscure ? 'Mostrar' : 'Ocultar',
                                          icon: Icon(
                                            _obscure
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                          onPressed: () => setState(
                                            () => _obscure = !_obscure,
                                          ),
                                        ),
                                      ),
                                      validator: (v) => Validators.required(
                                        v,
                                        'La contraseña',
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            onTap: busy
                                                ? null
                                                : () => setState(
                                                      () => _remember =
                                                          !_remember,
                                                    ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Checkbox(
                                                  value: _remember,
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  onChanged: busy
                                                      ? null
                                                      : (v) => setState(
                                                            () => _remember =
                                                                v ?? false,
                                                          ),
                                                ),
                                                Flexible(
                                                  child: Text(
                                                    'Recordarme',
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme.bodyMedium,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: busy
                                              ? null
                                              : () => Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          const ForgotPasswordScreen(),
                                                    ),
                                                  ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Neon.pink,
                                            visualDensity:
                                                VisualDensity.compact,
                                          ),
                                          child: const Text(
                                            '¿Olvidaste tu contraseña?',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 14),
                                    NeonButton(
                                      onPressed: busy ? null : _signIn,
                                      child: _loading
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                              ),
                                            )
                                          : const Text('Iniciar sesión'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            NeonButton.icon(
                              outlined: true,
                              onPressed: busy ? null : _google,
                              icon: _googleLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.g_mobiledata_rounded,
                                      size: 30,
                                    ),
                              label: const Text('Continuar con Google'),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '¿No tienes cuenta?',
                                  style: theme.textTheme.bodyMedium,
                                ),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const RegisterScreen(),
                                            ),
                                          ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Neon.pink,
                                  ),
                                  child: const Text(
                                    'Crear cuenta',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

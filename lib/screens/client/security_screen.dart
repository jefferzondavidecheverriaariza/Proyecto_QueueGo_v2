import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  final _facade = ServiceLocator.facade;
  final _formKey = GlobalKey<FormState>();

  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _obscure = true;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await _facade.changePassword(
        currentPassword: _current.text,
        newPassword: _new.text,
      );

      if (!mounted) return;

      _current.clear();
      _new.clear();
      _confirm.clear();
      AppFeedback.success(context, 'Contraseña actualizada.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _signOut({required bool everywhere}) async {
    final ok = await AppFeedback.confirm(
      context,
      title: everywhere ? 'Cerrar en todos los dispositivos' : 'Cerrar sesión',
      message: everywhere
          ? 'Se cerrará tu sesión en todos los dispositivos donde hayas entrado.'
          : '¿Seguro que quieres cerrar tu sesión?',
      confirmLabel: 'Cerrar sesión',
    );

    if (!ok) return;

    try {
      await _facade.signOut(allDevices: everywhere);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lastSignIn = _facade.lastSignInAt;

    return Scaffold(
      appBar: AppBar(title: const Text('Seguridad')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Sesión actual',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.mail_outline),
            title: Text(_facade.currentEmail ?? '—'),
            subtitle: Text(
              lastSignIn == null
                  ? 'Sesión activa'
                  : 'Último acceso: ${Formatters.dateTime(lastSignIn)}',
            ),
          ),
          const Divider(height: 32),
          Text(
            'Cambiar contraseña',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _current,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Contraseña actual',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: (v) =>
                      Validators.required(v, 'La contraseña actual'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _new,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'Nueva contraseña',
                    helperText: 'Mínimo 8 caracteres, con letras y números',
                  ),
                  validator: Validators.password,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'Confirmar nueva contraseña',
                  ),
                  validator: Validators.confirmPassword(() => _new.text),
                ),
                const SizedBox(height: 16),
                NeonButton(
                  onPressed: _saving ? null : _changePassword,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Actualizar contraseña'),
                ),
              ],
            ),
          ),
          const Divider(height: 32),
          NeonButton.icon(
        outlined: true,
            onPressed: () => _signOut(everywhere: false),
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => _signOut(everywhere: true),
            child: const Text('Cerrar sesión en todos los dispositivos'),
          ),
        ],
      ),
    );
  }
}

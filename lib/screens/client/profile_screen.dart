import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../models/profile.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/action_tile.dart';
import '../../widgets/profile_menu_item.dart';
import 'addresses_screen.dart';
import 'appearance_screen.dart';
import 'my_data_screen.dart';
import 'payment_methods_screen.dart';
import 'security_screen.dart';

/// Perfil en mosaicos (sin lista larga). Las notificaciones NO están aquí:
/// se abren desde la campana del encabezado de Inicio.
class ProfileScreen extends StatefulWidget {
  final ValueNotifier<Profile?> profile;

  /// Direcciones y métodos de pago aplican a clientes y negocios (no a repartidores).
  final bool showAddresses;
  final bool showPaymentMethods;

  /// Opciones propias del rol (datos del negocio, vehículo, QR, pase...).
  final List<Widget> Function(
    BuildContext context,
    Future<void> Function(Widget) open,
  )?
  extraItems;

  const ProfileScreen({
    super.key,
    required this.profile,
    this.showAddresses = true,
    this.showPaymentMethods = true,
    this.extraItems,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _facade = ServiceLocator.facade;

  bool _uploading = false;

  Future<void> _reloadProfile() async {
    try {
      widget.profile.value = await _facade.currentProfile();
    } catch (_) {
      // Se conserva el perfil que ya se mostraba.
    }
  }

  Future<void> _changePhoto() async {
    final source = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(sheetContext, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(sheetContext, false),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    setState(() => _uploading = true);

    try {
      final image = await _facade.pickImage(fromCamera: source);
      if (image == null) return;

      await _facade.changeAvatar(image.bytes, image.contentType);
      await _reloadProfile();

      if (mounted) AppFeedback.success(context, 'Foto de perfil actualizada.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    await _reloadProfile();
  }

  Future<void> _signOut() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Cerrar sesión',
      message: '¿Seguro que quieres cerrar tu sesión?',
      confirmLabel: 'Cerrar sesión',
    );

    if (!ok) return;

    try {
      await _facade.signOut();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ValueListenableBuilder<Profile?>(
      valueListenable: widget.profile,
      builder: (context, profile, _) {
        final url = profile?.avatarUrl;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 44, 18, 12),
          child: Column(
            children: [
              Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const SweepGradient(colors: Neon.ring),
                      boxShadow: [
                        BoxShadow(
                          color: Neon.violet.withValues(alpha: 0.55),
                          blurRadius: 28,
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 46,
                      backgroundImage: url != null && url.isNotEmpty
                          ? NetworkImage(url)
                          : null,
                      child: url == null || url.isEmpty
                          ? const Icon(Icons.person_outline, size: 44)
                          : null,
                    ),
                  ),
                  if (_uploading)
                    const Positioned.fill(child: CircularProgressIndicator()),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Material(
                      color: Neon.violet,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _uploading ? null : _changePhoto,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                profile?.fullName.isNotEmpty == true
                    ? profile!.fullName
                    : 'Mi perfil',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Neon.violet.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Neon.violet.withValues(alpha: 0.5)),
                ),
                child: Text(
                  Roles.label(profile?.role),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              MenuGrid(
                tileHeight: 84,
                gap: 10,
                children: [
                  ProfileMenuItem(
                    icon: Icons.badge_outlined,
                    title: 'Mis datos',
                    color: Neon.violet,
                    onTap: () => _push(MyDataScreen(profile: profile)),
                  ),
                  if (widget.extraItems != null)
                    ...widget.extraItems!(context, _push),
                  if (widget.showAddresses)
                    ProfileMenuItem(
                      icon: Icons.place_outlined,
                      title: 'Direcciones',
                      color: Neon.cyan,
                      onTap: () => _push(const AddressesScreen()),
                    ),
                  if (widget.showPaymentMethods)
                    ProfileMenuItem(
                      icon: Icons.payments_outlined,
                      title: 'Métodos de pago',
                      color: Neon.lime,
                      onTap: () => _push(const PaymentMethodsScreen()),
                    ),
                  ProfileMenuItem(
                    icon: Icons.palette_outlined,
                    title: 'Apariencia',
                    color: Neon.pink,
                    onTap: () => _push(const AppearanceScreen()),
                  ),
                  ProfileMenuItem(
                    icon: Icons.lock_outline,
                    title: 'Seguridad',
                    color: Neon.amber,
                    onTap: () => _push(const SecurityScreen()),
                  ),
                  ProfileMenuItem(
                    icon: Icons.logout_rounded,
                    title: 'Cerrar sesión',
                    color: const Color(0xFFFF5470),
                    onTap: _signOut,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/validators.dart';
import '../../models/admin_models.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';

/// Usuarios por rol: aprobar / rechazar negocios y repartidores y
/// activar o desactivar cuentas.
class CentralUsersTab extends StatelessWidget {
  final ValueNotifier<int> refresh;
  final VoidCallback onChanged;

  const CentralUsersTab({
    super.key,
    required this.refresh,
    required this.onChanged,
  });

  Future<void> _inviteCourier(BuildContext context) async {
    final invited = await showDialog<bool>(
      context: context,
      builder: (_) => const _InviteCourierDialog(),
    );

    if (invited != true || !context.mounted) return;

    onChanged();
    AppFeedback.success(context, 'Invitación enviada al repartidor.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Usuarios',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _inviteCourier(context),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Invitar'),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Clientes'),
              Tab(text: 'Negocios'),
              Tab(text: 'Repartidores'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _UserList(
                  role: Roles.cliente,
                  refresh: refresh,
                  onChanged: onChanged,
                ),
                _UserList(
                  role: Roles.negocio,
                  refresh: refresh,
                  onChanged: onChanged,
                ),
                _UserList(
                  role: Roles.repartidor,
                  refresh: refresh,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteCourierDialog extends StatefulWidget {
  const _InviteCourierDialog();

  @override
  State<_InviteCourierDialog> createState() => _InviteCourierDialogState();
}

class _InviteCourierDialogState extends State<_InviteCourierDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _documentNumber = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _vehiclePlate = TextEditingController();

  String _documentType = DocumentTypes.person.first;
  String _vehicleType = VehicleTypes.all.first;
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _documentNumber.dispose();
    _phone.dispose();
    _email.dispose();
    _vehiclePlate.dispose();
    super.dispose();
  }

  Future<void> _sendInvitation() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _sending = true);
    try {
      await ServiceLocator.central.inviteCourier(
        fullName: _name.text,
        documentType: _documentType,
        documentNumber: _documentNumber.text,
        phone: _phone.text,
        email: _email.text,
        vehicleType: _vehicleType,
        vehiclePlate: _vehiclePlate.text,
      );

      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) AppFeedback.error(context, error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Invitar repartidor'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nombre completo',
                  ),
                  validator: (value) {
                    if ((value?.trim().length ?? 0) < 2) {
                      return 'Escribe al menos 2 caracteres.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _documentType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de documento',
                  ),
                  items: [
                    for (final type in DocumentTypes.person)
                      DropdownMenuItem(value: type, child: Text(type)),
                  ],
                  onChanged: _sending
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _documentType = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _documentNumber,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Documento'),
                  validator: Validators.documentNumber,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Teléfono'),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _vehicleType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de vehículo',
                  ),
                  items: [
                    for (final type in VehicleTypes.all)
                      DropdownMenuItem(value: type, child: Text(type)),
                  ],
                  onChanged: _sending
                      ? null
                      : (value) {
                          if (value != null) {
                            setState(() => _vehicleType = value);
                          }
                        },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vehiclePlate,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(labelText: 'Placa'),
                  validator: (value) {
                    final plate = value?.trim() ?? '';
                    if (plate.length < 3 || plate.length > 12) {
                      return 'La placa debe tener entre 3 y 12 caracteres.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'El repartidor recibirá un correo para activar su cuenta. '
                  'Luego podrás revisar y aprobar su perfil desde esta sección.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _sendInvitation,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Enviar invitación'),
        ),
      ],
    );
  }
}

class _UserList extends StatefulWidget {
  final String role;
  final ValueNotifier<int> refresh;
  final VoidCallback onChanged;

  const _UserList({
    required this.role,
    required this.refresh,
    required this.onChanged,
  });

  @override
  State<_UserList> createState() => _UserListState();
}

class _UserListState extends State<_UserList>
    with AutomaticKeepAliveClientMixin {
  final _central = ServiceLocator.central;
  final _searchController = TextEditingController();

  List<AdminUser> _users = [];
  String _searchTerm = '';
  bool _loading = true;
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_silent);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_silent);
    _searchController.dispose();
    super.dispose();
  }

  void _silent() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final users = await _central.users(widget.role);
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _users.isEmpty;
      });
    }
  }

  Future<void> _verify(AdminUser user, String status) async {
    final id = user.roleProfileId;
    if (id == null) return;

    final approve = status == Verification.aprobado;
    final ok = await AppFeedback.confirm(
      context,
      title: approve ? 'Aprobar cuenta' : 'Rechazar cuenta',
      message: '¿${approve ? 'Aprobar' : 'Rechazar'} a ${user.fullName}?',
      confirmLabel: approve ? 'Aprobar' : 'Rechazar',
    );

    if (!ok) return;

    try {
      await _central.setVerification(
        role: user.role,
        roleProfileId: id,
        status: status,
      );
      widget.onChanged();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _toggleActive(AdminUser user, bool active) async {
    try {
      await _central.setUserActive(user.id, active);
      widget.onChanged();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _deactivateCourier(AdminUser user) async {
    final confirmed = await AppFeedback.confirm(
      context,
      title: 'Desactivar repartidor',
      message:
          'Se quitará el acceso y dejará de recibir servicios nuevos. '
          'Su historial se conservará y podrás reactivarlo después.',
      confirmLabel: 'Desactivar',
    );
    if (!confirmed) return;

    try {
      await _central.setUserActive(user.id, false);
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onChanged();
      AppFeedback.success(
        context,
        'Repartidor desactivado; historial conservado.',
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _showDetails(AdminUser user) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          user.fullName.isEmpty ? '(sin nombre)' : user.fullName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _UserDetailRow(
                  icon: Icons.badge_outlined,
                  label: Roles.label(user.role),
                  value: user.active ? 'Cuenta activa' : 'Cuenta inactiva',
                ),
                _UserDetailRow(
                  icon: Icons.email_outlined,
                  label: 'Correo',
                  value: user.email,
                ),
                _UserDetailRow(
                  icon: Icons.phone_outlined,
                  label: 'Teléfono',
                  value: user.phone ?? 'No registrado',
                ),
                if (user.role != Roles.repartidor)
                  _UserDetailRow(
                    icon: Icons.place_outlined,
                    label: 'Dirección',
                    value: user.address ?? 'No registrada',
                  ),
                if (user.businessName != null)
                  _UserDetailRow(
                    icon: Icons.storefront_outlined,
                    label: 'Negocio',
                    value: user.businessName!,
                  ),
                if (user.vehicle != null)
                  _UserDetailRow(
                    icon: Icons.two_wheeler_outlined,
                    label: 'Vehículo y placa',
                    value: user.vehicle!,
                  ),
                if (user.verificationStatus != null)
                  _UserDetailRow(
                    icon: Icons.verified_outlined,
                    label: 'Verificación',
                    value: Verification.label(user.verificationStatus!),
                  ),
                _UserDetailRow(
                  icon: Icons.receipt_long_outlined,
                  label: user.role == Roles.repartidor
                      ? 'Domicilios completados'
                      : 'Pedidos realizados',
                  value: '${user.serviceCount}',
                ),
                if (user.role == Roles.repartidor) ...[
                  const Divider(height: 24),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, color: Colors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          user.courierRatingCount == 0
                              ? 'Aún sin calificaciones'
                              : '${user.courierRating.toStringAsFixed(1)} de 5'
                                    ' · ${user.courierRatingCount} calificación(es)',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (user.role == Roles.repartidor && user.active)
            TextButton.icon(
              onPressed: () => _deactivateCourier(user),
              icon: const Icon(Icons.person_off_outlined),
              label: const Text('Desactivar repartidor'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar los usuarios',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final query = _searchTerm.trim().toLowerCase();
    final filteredUsers = _users.where((user) {
      if (query.isEmpty) return true;
      final searchable = [
        user.fullName,
        user.email,
        user.phone ?? '',
        user.businessName ?? '',
        user.vehicle ?? '',
        user.address ?? '',
      ].join(' ').toLowerCase();
      return searchable.contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchTerm = value),
            decoration: InputDecoration(
              hintText: 'Buscar ${Roles.label(widget.role).toLowerCase()}...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchTerm.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpiar búsqueda',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchTerm = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _users.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.groups_outlined,
                        title: 'Aún no hay usuarios en esta categoría',
                      ),
                    ],
                  )
                : filteredUsers.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No encontramos coincidencias',
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: filteredUsers.length,
                    itemBuilder: (context, i) {
                      final user = filteredUsers[i];
                      final needsReview =
                          user.roleProfileId != null &&
                          user.verificationStatus != Verification.aprobado;
                      final summary = [
                        user.email,
                        if ((user.phone ?? '').isNotEmpty) user.phone!,
                        if ((user.businessName ?? '').isNotEmpty)
                          user.businessName!,
                        if ((user.vehicle ?? '').isNotEmpty) user.vehicle!,
                      ].join(' · ');

                      return Card(
                        elevation: 0,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Column(
                            children: [
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  user.fullName.isEmpty
                                      ? '(sin nombre)'
                                      : user.fullName,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                subtitle: Text(
                                  summary,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: Switch(
                                  value: user.active,
                                  onChanged: (active) =>
                                      _toggleActive(user, active),
                                ),
                                onTap: () => _showDetails(user),
                              ),
                              if (needsReview) ...[
                                const Divider(height: 1),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Wrap(
                                    spacing: 8,
                                    children: [
                                      FilledButton(
                                        onPressed: () => _verify(
                                          user,
                                          Verification.aprobado,
                                        ),
                                        child: const Text('Aprobar'),
                                      ),
                                      OutlinedButton(
                                        onPressed:
                                            user.verificationStatus ==
                                                Verification.rechazado
                                            ? null
                                            : () => _verify(
                                                user,
                                                Verification.rechazado,
                                              ),
                                        child: const Text('Rechazar'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _UserDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _UserDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(value, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

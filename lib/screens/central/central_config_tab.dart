import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/prompt_dialogs.dart';
import '../../core/theme/neon_palette.dart';
import '../../widgets/neon/action_tile.dart';
import '../../widgets/profile_menu_item.dart';
import '../client/appearance_screen.dart';
import '../client/security_screen.dart';
import 'central_incidents_screen.dart';
import 'central_reports_screen.dart';
import 'central_company_settings_screen.dart';
import 'central_tariffs_screen.dart';

/// Configuración de Central: tarifas, pase diario, incidencias, reportes.
class CentralConfigTab extends StatefulWidget {
  final ValueNotifier<int> refresh;
  final VoidCallback onChanged;

  const CentralConfigTab({
    super.key,
    required this.refresh,
    required this.onChanged,
  });

  @override
  State<CentralConfigTab> createState() => _CentralConfigTabState();
}

class _CentralConfigTabState extends State<CentralConfigTab> {
  final _central = ServiceLocator.central;
  final _facade = ServiceLocator.facade;

  double? _passAmount;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_loadAmount);
    _loadAmount();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_loadAmount);
    super.dispose();
  }

  Future<void> _loadAmount() async {
    try {
      final amount = await _central.dailyPassAmount();
      if (mounted) setState(() => _passAmount = amount);
    } catch (_) {
      // Se muestra sin valor si no se pudo cargar.
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    widget.onChanged();
  }

  Future<void> _editPass() async {
    final value = await showNumberPrompt(
      context,
      title: 'Valor del pase diario',
      label: 'Valor en COP',
      prefix: '\$ ',
      initial: _passAmount,
    );

    if (value == null || !mounted) return;

    try {
      await _central.setDailyPassAmount(value);
      await _loadAmount();
      if (mounted) AppFeedback.success(context, 'Valor del pase actualizado.');
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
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

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 36, 18, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Configuración',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Administra la operación de QueueGo.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          MenuGrid(
            tileHeight: 84,
            gap: 10,
            children: [
              ProfileMenuItem(
                icon: Icons.business_outlined,
                title: 'Datos de la Central',
                subtitle: 'Empresa, NIT y contacto',
                color: Neon.violet,
                onTap: () => _open(const CentralCompanySettingsScreen()),
              ),
              ProfileMenuItem(
                icon: Icons.sell_outlined,
                title: 'Tarifas y servicios',
                subtitle: 'Precios y tiempos',
                color: Neon.violet,
                onTap: () => _open(const CentralTariffsScreen()),
              ),
              ProfileMenuItem(
                icon: Icons.confirmation_number_outlined,
                title: 'Pase diario',
                subtitle: _passAmount == null
                    ? null
                    : Formatters.cop(_passAmount!),
                color: Neon.cyan,
                onTap: _editPass,
              ),
              ProfileMenuItem(
                icon: Icons.report_problem_outlined,
                title: 'Incidencias',
                color: Neon.amber,
                onTap: () => _open(const CentralIncidentsScreen()),
              ),
              ProfileMenuItem(
                icon: Icons.bar_chart_rounded,
                title: 'Reportes y pagos',
                color: Neon.lime,
                onTap: () => _open(const CentralReportsScreen()),
              ),
              ProfileMenuItem(
                icon: Icons.palette_outlined,
                title: 'Apariencia',
                color: Neon.pink,
                onTap: () => _open(const AppearanceScreen()),
              ),
              ProfileMenuItem(
                icon: Icons.lock_outline,
                title: 'Seguridad',
                color: Neon.violet,
                onTap: () => _open(const SecurityScreen()),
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
  }
}

/// Diálogo para editar el valor del pase. El controlador del campo vive y se
/// libera dentro del propio diálogo (evita errores al cerrarlo).
class _AmountDialog extends StatefulWidget {
  final double? initial;

  const _AmountDialog({required this.initial});

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial == null ? '' : widget.initial!.round().toString(),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Valor del pase diario'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Valor en COP',
          prefixText: '\$ ',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            double.tryParse(
              _controller.text.replaceAll('.', '').replaceAll(' ', '').trim(),
            ),
          ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_models.dart';
import '../../models/profile.dart';
import '../../patterns/creational/abstract_factory/menu_factory.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/glass_card.dart';
import '../../widgets/neon/neon_button.dart';
import '../../widgets/queuego_logo.dart';
import 'central_incidents_screen.dart';
import 'central_reports_screen.dart';

class CentralHomeTab extends StatefulWidget {
  final ValueNotifier<Profile?> profile;
  final ValueNotifier<int> refresh;
  final RoleWelcome Function(String firstName) welcome;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onChanged;

  const CentralHomeTab({
    super.key,
    required this.profile,
    required this.refresh,
    required this.welcome,
    required this.onSelectTab,
    required this.onChanged,
  });

  @override
  State<CentralHomeTab> createState() => _CentralHomeTabState();
}

class _CentralHomeTabState extends State<CentralHomeTab> {
  final _central = ServiceLocator.central;

  AdminStats? _stats;
  List<AdminCourier> _couriers = [];
  List<AdminService> _waitingServices = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_silent);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_silent);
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
      final results = await Future.wait([
        _central.stats(),
        _central.couriers(),
        _central.services(status: 'activos', limit: 500),
      ]);

      if (!mounted) return;

      setState(() {
        _stats = results[0] as AdminStats;
        _couriers = results[1] as List<AdminCourier>;
        _waitingServices = (results[2] as List<AdminService>)
            .where((service) => service.courierName == null)
            .toList();
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _stats == null;
      });
    }
  }

  Future<void> _confirmPass(AdminCourier courier) async {
    final id = courier.passId;
    if (id == null) return;

    final ok = await AppFeedback.confirm(
      context,
      title: 'Verificar pase',
      message:
          'Confirma que recibiste el pago del pase de ${courier.name} '
          '(referencia: ${courier.passReference ?? '—'}).',
      confirmLabel: 'Verificar pago',
    );

    if (!ok) return;

    try {
      await _central.confirmCourierPass(id);
      if (mounted) AppFeedback.success(context, 'Pase verificado.');
      widget.onChanged();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
    widget.onChanged();
  }

  Widget _courierCard(BuildContext context, AdminCourier c) {
    final theme = Theme.of(context);
    final canVerify =
        c.passId != null &&
        c.passStatus != 'pagado' &&
        (c.passReference ?? '').isNotEmpty;

    final details = [
      '${c.available ? 'Disponible' : 'No disponible'} · ${c.activeServices} activo(s)',
      'Pase: ${c.passStatus ?? 'sin generar'}',
      if (c.locationUpdatedAt != null)
        'GPS ${Formatters.dateTime(c.locationUpdatedAt!)}',
    ].join('\n');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Icon(
                Icons.circle,
                size: 12,
                color: c.available ? Neon.lime : theme.colorScheme.outline,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(details, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            if (canVerify) ...[
              const SizedBox(width: 8),
              NeonButton.compact(
                onPressed: () => _confirmPass(c),
                child: const Text('Verificar pase'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    final stats = _stats;
    if (_failed || stats == null) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar el panel',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final pendingPasses = _couriers
        .where(
          (courier) =>
              courier.passId != null &&
              courier.passStatus != 'pagado' &&
              (courier.passReference ?? '').isNotEmpty,
        )
        .toList();
    final oldestWaitingMinutes = _waitingServices.isEmpty
        ? 0
        : _waitingServices
              .map(
                (service) => DateTime.now()
                    .difference(service.createdAt.toLocal())
                    .inMinutes
                    .clamp(0, 1000000),
              )
              .reduce((a, b) => a > b ? a : b);

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: LinearGradient(
                  colors: [
                    Neon.pink.withValues(alpha: 0.38),
                    Neon.violet.withValues(alpha: 0.5),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                boxShadow: [
                  BoxShadow(
                    color: Neon.violet.withValues(alpha: 0.28),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: ValueListenableBuilder<Profile?>(
                      valueListenable: widget.profile,
                      builder: (context, p, _) {
                        final copy = widget.welcome(p?.firstName ?? 'Central');
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const QueueGoLogo(height: 30),
                            const SizedBox(height: 10),
                            Text(
                              copy.title,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              copy.subtitle,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (stats.openIncidents > 0)
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _open(const CentralIncidentsScreen()),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.report_problem_outlined,
                                color: Neon.amber,
                              ),
                              Text(
                                '${stats.openIncidents} incid.',
                                style: theme.textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Accesos rápidos',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 720 ? 4 : 2;
                const gap = 10.0;
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                final actions = <_DashboardAction>[
                  _DashboardAction(
                    Icons.local_shipping_outlined,
                    '${stats.active}',
                    'Servicios activos',
                    Neon.amber,
                    () => widget.onSelectTab(2),
                  ),
                  _DashboardAction(
                    Icons.how_to_reg_outlined,
                    '${stats.pendingApprovals}',
                    'Por aprobar',
                    Neon.pink,
                    () => widget.onSelectTab(1),
                  ),
                  _DashboardAction(
                    Icons.bar_chart_rounded,
                    Formatters.cop(stats.revenue),
                    'Reportes y pagos',
                    Neon.lime,
                    () => _open(const CentralReportsScreen()),
                  ),
                  _DashboardAction(
                    Icons.report_problem_outlined,
                    '${stats.openIncidents}',
                    'Incidencias abiertas',
                    Neon.cyan,
                    () => _open(const CentralIncidentsScreen()),
                  ),
                ];

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final action in actions)
                      SizedBox(
                        width: width,
                        child: _DashboardActionCard(action: action),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            if (_waitingServices.isNotEmpty) ...[
              GlassCard(
                onTap: () => widget.onSelectTab(2),
                gradient: LinearGradient(
                  colors: [
                    Neon.amber.withValues(alpha: 0.22),
                    Neon.pink.withValues(alpha: 0.12),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_search_rounded,
                      color: Neon.amber,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_waitingServices.length} '
                            '${_waitingServices.length == 1 ? 'servicio espera' : 'servicios esperan'} '
                            'repartidor',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${stats.couriersAvailable} repartidores disponibles · '
                            'el más antiguo lleva '
                            '${_waitDuration(oldestWaitingMinutes)}. Toca para revisar.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final serviceChart = _BarChartCard(
                  title: 'Servicios por estado',
                  items: [
                    _BarDatum('En curso', stats.active, Neon.amber),
                    _BarDatum('Completados', stats.completed, Neon.lime),
                    _BarDatum('Cancelados', stats.cancelled, Neon.pink),
                  ],
                );
                final userChart = _BarChartCard(
                  title: 'Usuarios por tipo',
                  items: [
                    _BarDatum('Clientes', stats.clients, Neon.cyan),
                    _BarDatum('Negocios', stats.businesses, Neon.pink),
                    _BarDatum('Repartidores', stats.couriers, Neon.amber),
                  ],
                );

                if (constraints.maxWidth < 680) {
                  return Column(
                    children: [
                      serviceChart,
                      const SizedBox(height: 10),
                      userChart,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: serviceChart),
                    const SizedBox(width: 10),
                    Expanded(child: userChart),
                  ],
                );
              },
            ),
            if (pendingPasses.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Pases por verificar (${pendingPasses.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              for (final courier in pendingPasses)
                _courierCard(context, courier),
            ],
          ],
        ),
      ),
    );
  }

  String _waitDuration(int minutes) {
    if (minutes < 1) return 'menos de un minuto';
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final remaining = minutes % 60;
    return remaining == 0 ? '$hours h' : '$hours h $remaining min';
  }
}

class _DashboardAction {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _DashboardAction(
    this.icon,
    this.value,
    this.label,
    this.color,
    this.onTap,
  );
}

class _DashboardActionCard extends StatelessWidget {
  final _DashboardAction action;

  const _DashboardActionCard({required this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GlassCard(
      onTap: action.onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Icon(action.icon, color: action.color, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action.value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  action.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios_rounded, size: 14),
        ],
      ),
    );
  }
}

class _BarDatum {
  final String label;
  final int value;
  final Color color;

  const _BarDatum(this.label, this.value, this.color);
}

class _BarChartCard extends StatelessWidget {
  final String title;
  final List<_BarDatum> items;

  const _BarChartCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxValue = items.fold<int>(
      0,
      (maximum, item) => item.value > maximum ? item.value : maximum,
    );

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          for (final item in items) ...[
            Row(
              children: [
                Expanded(
                  child: Text(item.label, style: theme.textTheme.bodySmall),
                ),
                Text(
                  '${item.value}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: maxValue == 0 ? 0 : item.value / maxValue,
                minHeight: 8,
                color: item.color,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

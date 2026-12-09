import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_models.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/neon/neon_button.dart';

/// Supervisión de servicios y de las asignaciones automáticas.
class CentralServicesTab extends StatefulWidget {
  final ValueNotifier<int> refresh;

  const CentralServicesTab({super.key, required this.refresh});

  @override
  State<CentralServicesTab> createState() => _CentralServicesTabState();
}

class _CentralServicesTabState extends State<CentralServicesTab> {
  final _central = ServiceLocator.central;

  static const Map<String, String?> _filters = {
    'Todos': null,
    'En curso': 'activos',
    'Sin asignar': 'sin_asignar',
    'Completados': ServiceStatus.completado,
    'Cancelados': ServiceStatus.cancelado,
  };

  String _filter = 'Todos';
  List<AdminService> _items = [];
  bool _loading = true;
  bool _failed = false;
  bool _assigning = false;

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
      final unassignedOnly = _filter == 'Sin asignar';
      final loaded = await _central.services(
        status: unassignedOnly ? 'activos' : _filters[_filter],
        limit: 500,
      );
      final items = unassignedOnly
          ? loaded.where((service) => service.courierName == null).toList()
          : loaded;
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _items.isEmpty;
      });
    }
  }

  /// Reintenta la asignación AUTOMÁTICA de los servicios que esperan repartidor.
  Future<void> _assignPending() async {
    setState(() => _assigning = true);

    try {
      final count = await _central.runAutoAssignment();
      if (!mounted) return;

      AppFeedback.info(
        context,
        count == 0
            ? 'No hay servicios en espera que se puedan asignar ahora.'
            : 'Se asignaron $count servicio(s) automáticamente.',
      );

      _load(silent: true);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
  }

  void _details(AdminService s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.serviceName,
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              StatusChip(status: s.status),
              const SizedBox(height: 14),
              Text('Solicitante: ${s.requesterName} (${s.requesterType})'),
              Text(
                'Repartidor (asignación automática): '
                '${s.courierName ?? 'sin asignar'}',
              ),
              const SizedBox(height: 8),
              Text('Recogida: ${s.pickupAddress}'),
              Text('Entrega: ${s.deliveryAddress}'),
              const SizedBox(height: 8),
              Text('Distancia: ${Formatters.km(s.distanceKm)}'),
              Text('Valor: ${Formatters.cop(s.price)}'),
              Text(
                'Pago: ${PaymentKinds.label(s.paymentMethod)} · ${s.paymentStatus}',
              ),
              Text('Solicitado: ${Formatters.dateTime(s.createdAt)}'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Servicios',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              NeonButton.compactIcon(
                outlined: true,
                onPressed: _assigning ? null : _assignPending,
                icon: _assigning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bolt_rounded),
                label: const Text('Asignar pendientes'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final name in _filters.keys)
                ChoiceChip(
                  label: Text(name),
                  selected: _filter == name,
                  onSelected: (_) {
                    setState(() => _filter = name);
                    _load();
                  },
                ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _failed
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'No pudimos cargar los servicios',
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Reintentar'),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _items.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 80),
                            EmptyState(
                              icon: Icons.local_shipping_outlined,
                              title: 'No hay servicios para mostrar',
                            ),
                          ],
                        )
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: _items.length,
                          itemBuilder: (context, i) {
                            final s = _items[i];
                            return Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: ListTile(
                                onTap: () => _details(s),
                                title: Text(
                                  '${s.serviceName} · ${Formatters.cop(s.price)}',
                                ),
                                subtitle: Text(
                                  '${s.requesterName}\n'
                                  'Repartidor: ${s.courierName ?? 'sin asignar'}',
                                ),
                                isThreeLine: true,
                                trailing: StatusChip(status: s.status),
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

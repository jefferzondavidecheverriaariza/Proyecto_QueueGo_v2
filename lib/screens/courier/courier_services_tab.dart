import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/courier_dashboard.dart';
import '../../models/courier_service.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import 'courier_service_screen.dart';
import '../../widgets/neon/neon_button.dart';

/// Servicios asignados automáticamente al repartidor (no los elige él).
class CourierServicesTab extends StatefulWidget {
  final ValueNotifier<CourierDashboardData?> data;
  final ValueNotifier<int> refresh;
  final VoidCallback onChanged;

  const CourierServicesTab({
    super.key,
    required this.data,
    required this.refresh,
    required this.onChanged,
  });

  @override
  State<CourierServicesTab> createState() => _CourierServicesTabState();
}

class _CourierServicesTabState extends State<CourierServicesTab> {
  final _courier = ServiceLocator.courier;

  List<CourierService> _items = [];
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
      final items = await _courier.myServices(history: false);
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

  Future<void> _open(CourierService service) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CourierServiceScreen(
          service: service,
          data: widget.data,
        ),
      ),
    );
    widget.onChanged();
    _load(silent: true);
  }

  String _action(String status) {
    switch (status) {
      case ServiceStatus.asignado:
        return 'Aceptar';
      case ServiceStatus.aceptado:
        return 'Ir a recoger';
      case ServiceStatus.enCamino:
        return 'Marcar recogido';
      case ServiceStatus.recogido:
        return 'Ir a entregar';
      case ServiceStatus.enEntrega:
        return 'Confirmar entrega';
      default:
        return 'Ver';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar tus servicios',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyState(
                  icon: Icons.local_shipping_outlined,
                  title: 'No tienes servicios asignados',
                  message:
                      'Cuando estés disponible y tengas el pase pagado, el sistema te asignará servicios automáticamente.',
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                Text(
                  'Servicios asignados',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                for (final item in _items)
                  Card(
                    elevation: 0,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: theme.colorScheme.outlineVariant),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _open(item),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.request.serviceName ?? 'Servicio',
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                                StatusChip(status: item.request.status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _Line(Icons.location_on, Colors.green,
                                item.request.pickupAddress),
                            const SizedBox(height: 4),
                            _Line(Icons.flag_rounded, Colors.red,
                                item.request.deliveryAddress),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Text(
                                  '${Formatters.km(item.request.distanceKm)} · '
                                  '${Formatters.cop(item.request.servicePrice)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                                const Spacer(),
                                NeonButton.compact(
                                  onPressed: () => _open(item),
                                  child: Text(_action(item.request.status)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Line extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _Line(this.icon, this.color, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

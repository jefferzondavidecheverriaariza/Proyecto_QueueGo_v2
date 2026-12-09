import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_models.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/location_map.dart';
import '../../widgets/neon/glass_card.dart';

class CentralCourierMapTab extends StatefulWidget {
  final ValueNotifier<int> refresh;

  const CentralCourierMapTab({super.key, required this.refresh});

  @override
  State<CentralCourierMapTab> createState() => _CentralCourierMapTabState();
}

class _CentralCourierMapTabState extends State<CentralCourierMapTab> {
  final _central = ServiceLocator.central;

  List<AdminCourier> _couriers = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_reload);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_reload);
    super.dispose();
  }

  void _reload() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final couriers = await _central.couriers();
      if (!mounted) return;
      setState(() {
        _couriers = couriers;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _couriers.isEmpty;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar el mapa',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final located = _couriers
        .where(
          (courier) => courier.latitude != null && courier.longitude != null,
        )
        .toList();
    final theme = Theme.of(context);
    final mapKey = located
        .map((courier) => '${courier.latitude},${courier.longitude}')
        .join(';');

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        children: [
          Text(
            'Mapa de repartidores',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ubicación reportada por repartidores aprobados.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          if (located.isEmpty)
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(
                    Icons.location_searching_rounded,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _couriers.isEmpty
                          ? 'Aún no hay repartidores aprobados.'
                          : 'No hay ubicaciones recientes de repartidores.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            )
          else
            LocationMap(
              key: ValueKey(mapKey),
              height: (MediaQuery.sizeOf(context).height * 0.42)
                  .clamp(240.0, 420.0)
                  .toDouble(),
              pins: [
                for (final courier in located)
                  MapPin(
                    latitude: courier.latitude!,
                    longitude: courier.longitude!,
                    icon: Icons.two_wheeler_rounded,
                    color: courier.available ? Neon.lime : Colors.grey,
                    label: courier.name,
                  ),
              ],
            ),
          const SizedBox(height: 14),
          Text(
            'Repartidores (${_couriers.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          if (_couriers.isEmpty)
            const EmptyState(
              icon: Icons.two_wheeler_outlined,
              title: 'No hay repartidores para mostrar',
            )
          else
            for (final courier in _couriers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.circle,
                        size: 12,
                        color: courier.available
                            ? Neon.lime
                            : theme.colorScheme.outline,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              courier.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '${courier.available ? 'Disponible' : 'No disponible'}'
                              ' · ${courier.activeServices} servicio(s) activo(s)',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (courier.locationUpdatedAt != null)
                              Text(
                                'Ubicación: ${Formatters.dateTime(courier.locationUpdatedAt!)}',
                                style: theme.textTheme.labelSmall,
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        courier.latitude != null && courier.longitude != null
                            ? Icons.location_on_outlined
                            : Icons.location_off_outlined,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

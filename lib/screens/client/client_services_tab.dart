import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/theme/neon_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/delivery_service.dart';
import '../../patterns/creational/factory_method/service_factory.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/neon/action_tile.dart';
import 'request_service_screen.dart';

/// Catálogo de servicios en mosaicos. Al elegir uno se abre la solicitud
/// con el tipo ya definido.
class ClientServicesTab extends StatefulWidget {
  final VoidCallback onChanged;
  final String requesterType;

  const ClientServicesTab({
    super.key,
    required this.onChanged,
    this.requesterType = Roles.cliente,
  });

  @override
  State<ClientServicesTab> createState() => _ClientServicesTabState();
}

class _ClientServicesTabState extends State<ClientServicesTab> {
  static const List<Color> _colors = [
    Neon.violet,
    Neon.cyan,
    Neon.pink,
    Neon.amber,
    Neon.lime,
  ];

  final _facade = ServiceLocator.facade;

  List<DeliveryService> _services = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final services = await _facade.catalog();
      if (!mounted) return;
      setState(() {
        _services = services;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _open(DeliveryService service) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RequestServiceScreen(
          service: service,
          requesterType: widget.requesterType,
        ),
      ),
    );
    widget.onChanged();
  }

  String _tariff(DeliveryService s) {
    if (s.includedMinutes > 0 && s.extraIntervalPrice > 0) {
      return '${Formatters.cop(s.basePrice)} · ${s.includedMinutes} min incl.';
    }
    if (s.pricePerKm > 0) {
      return 'Desde ${Formatters.cop(s.basePrice)}';
    }
    return Formatters.cop(s.basePrice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar los servicios',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '¿Qué necesitas?',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Elige un servicio. Nosotros asignamos al repartidor.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            MenuGrid(
              tileHeight: 84,
              gap: 10,
              children: [
                for (var i = 0; i < _services.length; i++)
                  Builder(
                    builder: (context) {
                      final type = ServiceTypeFactory.fromService(_services[i]);
                      return ActionTile(
                        compact: true,
                        icon: type.icon,
                        title: type.data.name,
                        subtitle: _tariff(type.data),
                        color: _colors[i % _colors.length],
                        onTap: () => _open(_services[i]),
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

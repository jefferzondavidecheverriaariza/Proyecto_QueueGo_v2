import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_models.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';

/// Incidencias reportadas por clientes, negocios y repartidores.
class CentralIncidentsScreen extends StatefulWidget {
  const CentralIncidentsScreen({super.key});

  @override
  State<CentralIncidentsScreen> createState() => _CentralIncidentsScreenState();
}

class _CentralIncidentsScreenState extends State<CentralIncidentsScreen> {
  final _central = ServiceLocator.central;

  List<Incident> _items = [];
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
      final items = await _central.incidents();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _resolve(Incident incident) async {
    try {
      await _central.resolveIncident(incident.id);
      _load();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Incidencias')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'No pudimos cargar las incidencias',
                  action: FilledButton(
                    onPressed: _load,
                    child: const Text('Reintentar'),
                  ),
                )
              : _items.isEmpty
                  ? const EmptyState(
                      icon: Icons.verified_outlined,
                      title: 'No hay incidencias',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _items.length,
                        itemBuilder: (context, i) {
                          final item = _items[i];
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
                              leading: Icon(
                                item.isOpen
                                    ? Icons.report_problem_outlined
                                    : Icons.check_circle_outline,
                                color: item.isOpen
                                    ? theme.colorScheme.error
                                    : Colors.green,
                              ),
                              title: Text(item.description),
                              subtitle: Text(
                                '${item.reporterName} · '
                                '${Formatters.dateTime(item.createdAt)}',
                              ),
                              trailing: item.isOpen
                                  ? TextButton(
                                      onPressed: () => _resolve(item),
                                      child: const Text('Resolver'),
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

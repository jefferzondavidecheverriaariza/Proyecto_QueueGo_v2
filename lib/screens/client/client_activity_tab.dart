import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../models/delivery_service.dart';
import '../../models/service_request.dart';
import '../../services/pdf_document_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/request_tile.dart';
import 'request_service_screen.dart';
import 'service_tracking_screen.dart';

/// Servicios activos e historial del cliente.
class ClientActivityTab extends StatefulWidget {
  final ValueNotifier<int> refresh;
  final VoidCallback onChanged;

  const ClientActivityTab({
    super.key,
    required this.refresh,
    required this.onChanged,
  });

  @override
  State<ClientActivityTab> createState() => _ClientActivityTabState();
}

class _ClientActivityTabState extends State<ClientActivityTab> {
  final _facade = ServiceLocator.facade;
  final _searchController = TextEditingController();

  List<ServiceRequest> _requests = [];
  bool _loading = true;
  bool _failed = false;
  String _query = '';
  _ActivityRange _range = _ActivityRange.all;

  @override
  void initState() {
    super.initState();
    widget.refresh.addListener(_silentLoad);
    _load();
  }

  @override
  void dispose() {
    widget.refresh.removeListener(_silentLoad);
    _searchController.dispose();
    super.dispose();
  }

  void _silentLoad() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final requests = await _facade.myRequests();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _open(ServiceRequest request) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceTrackingScreen(requestId: request.id),
      ),
    );
    widget.onChanged();
  }

  Future<void> _repeat(ServiceRequest request) async {
    try {
      final services = await _facade.catalog();
      if (!mounted) return;

      DeliveryService? service;
      for (final item in services) {
        if (item.id == request.deliveryServiceId) {
          service = item;
          break;
        }
      }

      if (service == null) {
        AppFeedback.info(
          context,
          'Este tipo de servicio ya no está disponible.',
        );
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RequestServiceScreen(
            service: service!,
            requesterType: request.requesterType,
            repeatFrom: request,
          ),
        ),
      );
      widget.onChanged();
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _exportReport() async {
    try {
      await PdfDocumentService.promptAndShareServiceReport(
        context: context,
        title: 'Reporte de servicios',
        ownerName: 'Cuenta QueueGo',
        entries: _requests.map(PdfReportEntry.fromRequest).toList(),
        loadEntries: (start, endExclusive) async {
          final requests = await _facade.myRequestsInRange(
            start: start,
            endExclusive: endExclusive,
          );
          return requests.map(PdfReportEntry.fromRequest).toList();
        },
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Widget _list(
    List<ServiceRequest> items,
    String emptyMessage, {
    bool showRepeat = false,
  }) {
    return RefreshIndicator(
      onRefresh: _load,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: _hasFilters
                      ? 'No encontramos servicios con esos filtros'
                      : emptyMessage,
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                for (final r in items)
                  RequestTile(
                    request: r,
                    onTap: () => _open(r),
                    onRepeat: showRepeat && (r.isCompleted || r.isCancelled)
                        ? () => _repeat(r)
                        : null,
                  ),
              ],
            ),
    );
  }

  bool get _hasFilters =>
      _query.trim().isNotEmpty || _range != _ActivityRange.all;

  List<ServiceRequest> _filter(List<ServiceRequest> requests) {
    final query = _query.trim().toLowerCase();
    final now = DateTime.now();

    return requests.where((request) {
      final matchesQuery =
          query.isEmpty ||
          [
            request.serviceName ?? '',
            request.pickupAddress,
            request.deliveryAddress,
          ].any((value) => value.toLowerCase().contains(query));

      final createdAt = request.createdAt.toLocal();
      final matchesRange = switch (_range) {
        _ActivityRange.all => true,
        _ActivityRange.lastSevenDays => !createdAt.isBefore(
          now.subtract(const Duration(days: 7)),
        ),
        _ActivityRange.thisMonth =>
          createdAt.year == now.year && createdAt.month == now.month,
      };

      return matchesQuery && matchesRange;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar tu actividad',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final active = _filter(_requests.where((r) => r.isActive).toList());
    final history = _filter(_requests.where((r) => !r.isActive).toList());

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Actividad',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Exportar reporte PDF',
                  onPressed: _exportReport,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Buscar servicio o dirección',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final range in _ActivityRange.values) ...[
                        if (range != _ActivityRange.all)
                          const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(range.label),
                          selected: _range == range,
                          onSelected: (_) => setState(() => _range = range),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          TabBar(
            tabs: [
              Tab(text: 'Activos (${active.length})'),
              Tab(text: 'Historial (${history.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _list(active, 'No tienes servicios en curso'),
                _list(history, 'Aún no tienes historial', showRepeat: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _ActivityRange {
  all('Todo'),
  lastSevenDays('7 días'),
  thisMonth('Este mes');

  final String label;

  const _ActivityRange(this.label);
}

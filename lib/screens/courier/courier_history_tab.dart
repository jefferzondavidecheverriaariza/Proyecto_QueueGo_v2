import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/courier_dashboard.dart';
import '../../models/courier_service.dart';
import '../../services/pdf_document_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/request_tile.dart';
import 'courier_service_screen.dart';

/// Historial de servicios del repartidor y valor gestionado.
class CourierHistoryTab extends StatefulWidget {
  final ValueNotifier<CourierDashboardData?> data;
  final ValueNotifier<int> refresh;

  const CourierHistoryTab({
    super.key,
    required this.data,
    required this.refresh,
  });

  @override
  State<CourierHistoryTab> createState() => _CourierHistoryTabState();
}

class _CourierHistoryTabState extends State<CourierHistoryTab> {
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

  Future<void> _exportReport() async {
    try {
      await PdfDocumentService.promptAndShareServiceReport(
        context: context,
        title: 'Reporte de servicios del domiciliario',
        ownerName: 'Repartidor',
        entries: _items.map(PdfReportEntry.fromCourier).toList(),
      );
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _generateCertificate() async {
    try {
      final data = await _courier.certificateData();
      await PdfDocumentService.shareCourierCertificate(data);
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final items = await _courier.myServices(history: true);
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_failed) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar tu historial',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    final completed = _items.where((s) => s.request.isCompleted).toList();
    final total = completed.fold<double>(
      0,
      (sum, s) => sum + s.request.servicePrice,
    );

    return RefreshIndicator(
      onRefresh: _load,
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                EmptyState(
                  icon: Icons.history_rounded,
                  title: 'Aún no tienes historial',
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Historial',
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
                    IconButton(
                      tooltip: 'Generar constancia de servicios',
                      onPressed: _generateCertificate,
                      icon: const Icon(Icons.workspace_premium_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${completed.length}',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text('Servicios completados'),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              Formatters.cop(total),
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text('Valor gestionado'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final item in _items)
                  RequestTile(
                    request: item.request,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CourierServiceScreen(
                          service: item,
                          data: widget.data,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

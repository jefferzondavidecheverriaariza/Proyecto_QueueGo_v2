import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../models/admin_models.dart';
import '../../services/pdf_document_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';

/// Reportes globales y consulta de pagos (Central).
class CentralReportsScreen extends StatefulWidget {
  const CentralReportsScreen({super.key});

  @override
  State<CentralReportsScreen> createState() => _CentralReportsScreenState();
}

class _CentralReportsScreenState extends State<CentralReportsScreen> {
  final _central = ServiceLocator.central;

  AdminStats? _stats;
  List<AdminService> _services = [];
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
      final results = await Future.wait([
        _central.stats(),
        _central.services(limit: 500),
      ]);

      if (!mounted) return;
      setState(() {
        _stats = results[0] as AdminStats;
        _services = results[1] as List<AdminService>;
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

  Future<void> _exportReport() async {
    final range = await PdfDocumentService.selectDateRange(context);
    if (range == null || !mounted) return;

    try {
      final endExclusive = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
      ).add(const Duration(days: 1));
      final services = await _central.reportServices(
        start: range.start,
        endExclusive: endExclusive,
      );
      if (!mounted) return;
      await PdfDocumentService.shareServiceReport(
        title: 'Reporte de operación',
        ownerName: 'Central',
        range: range,
        entries: services.map(PdfReportEntry.fromAdmin).toList(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF listo para guardar o compartir.')),
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = _stats;

    Widget body;

    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_failed || stats == null) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar los reportes',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    } else {
      final billable = _services.where(
        (s) => s.status != ServiceStatus.cancelado,
      );

      double byMethod(String method) => billable
          .where((s) => s.paymentMethod == method)
          .fold<double>(0, (sum, s) => sum + s.price);

      final byType = <String, int>{};
      for (final s in _services) {
        byType[s.serviceName] = (byType[s.serviceName] ?? 0) + 1;
      }

      final recentPayments = _services
          .where((s) => s.paymentMethod != null)
          .take(15)
          .toList();

      body = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Resumen', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Row('Servicios totales', '${stats.services}'),
          _Row('Completados', '${stats.completed}'),
          _Row('Cancelados', '${stats.cancelled}'),
          _Row('En curso', '${stats.active}'),
          _Row('Ingresos (completados)', Formatters.cop(stats.revenue)),
          const Divider(height: 28),
          Text('Pagos por método', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          _Row('Efectivo', Formatters.cop(byMethod(PaymentKinds.efectivo))),
          _Row('QR', Formatters.cop(byMethod(PaymentKinds.qr))),
          const Divider(height: 28),
          Text('Servicios por tipo', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final e
              in (byType.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value))))
            _Row(e.key, '${e.value}'),
          const Divider(height: 28),
          Text('Pagos recientes', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (recentPayments.isEmpty)
            const Text('Aún no hay pagos registrados.')
          else
            for (final s in recentPayments)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${s.serviceName} · ${Formatters.cop(s.price)}'),
                subtitle: Text(
                  '${s.requesterName}\n'
                  '${PaymentKinds.label(s.paymentMethod)} · ${s.paymentStatus} · '
                  '${Formatters.dateTime(s.createdAt)}',
                ),
                isThreeLine: true,
              ),
          const SizedBox(height: 8),
          Text(
            'El resumen en pantalla muestra hasta 500 servicios recientes. '
            'El PDF consulta todos los servicios del periodo seleccionado.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportes y pagos'),
        actions: [
          IconButton(
            tooltip: 'Exportar reporte PDF',
            onPressed: _loading ? null : _exportReport,
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

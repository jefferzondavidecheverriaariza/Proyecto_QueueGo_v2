import 'package:flutter/material.dart';

import '../../core/di/service_locator.dart';
import '../../core/utils/formatters.dart';
import '../../patterns/structural/facade/business_facade.dart';
import '../../services/pdf_document_service.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/empty_state.dart';

const List<String> _monthNames = [
  'Ene',
  'Feb',
  'Mar',
  'Abr',
  'May',
  'Jun',
  'Jul',
  'Ago',
  'Sep',
  'Oct',
  'Nov',
  'Dic',
];

/// Reportes y estadísticas del negocio.
class BusinessReportsTab extends StatefulWidget {
  final ValueNotifier<int> refresh;

  const BusinessReportsTab({super.key, required this.refresh});

  @override
  State<BusinessReportsTab> createState() => _BusinessReportsTabState();
}

class _BusinessReportsTabState extends State<BusinessReportsTab> {
  final _business = ServiceLocator.business;

  BusinessReport? _report;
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

  Future<void> _exportReport(BusinessReport report) async {
    try {
      await PdfDocumentService.promptAndShareServiceReport(
        context: context,
        title: 'Reporte del negocio',
        ownerName: 'Cuenta del negocio',
        entries: report.requests.map(PdfReportEntry.fromRequest).toList(),
        loadEntries: (start, endExclusive) async {
          final requests = await _business.reportRequests(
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

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }

    try {
      final report = await _business.report();
      if (!mounted) return;
      setState(() {
        _report = report;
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (_loading) return const Center(child: CircularProgressIndicator());

    final report = _report;
    if (_failed || report == null) {
      return EmptyState(
        icon: Icons.cloud_off_outlined,
        title: 'No pudimos cargar los reportes',
        action: FilledButton(onPressed: _load, child: const Text('Reintentar')),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Reportes',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Exportar reporte PDF',
                onPressed: () => _exportReport(report),
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Metric(
                'Domicilios',
                '${report.total}',
                Icons.local_shipping_outlined,
              ),
              _Metric(
                'Completados',
                '${report.completed}',
                Icons.check_circle_outline,
              ),
              _Metric(
                'Cancelados',
                '${report.cancelled}',
                Icons.cancel_outlined,
              ),
              _Metric('En curso', '${report.active}', Icons.timelapse_rounded),
              _Metric(
                'Gasto del mes',
                Formatters.cop(report.monthSpend),
                Icons.payments_outlined,
              ),
              _Metric(
                'Gasto total',
                Formatters.cop(report.totalSpend),
                Icons.account_balance_wallet_outlined,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Servicios por mes',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          _Bars(
            labels: [
              for (final m in report.months) _monthNames[m.month.month - 1],
            ],
            values: [for (final m in report.months) m.services.toDouble()],
            format: (v) => v.toInt().toString(),
          ),
          const SizedBox(height: 24),
          Text(
            'Gasto mensual',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          _Bars(
            labels: [
              for (final m in report.months) _monthNames[m.month.month - 1],
            ],
            values: [for (final m in report.months) m.spend],
            format: Formatters.cop,
          ),
          const SizedBox(height: 24),
          Text(
            'Servicios por tipo',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          if (report.byType.isEmpty)
            const Text('Aún no hay servicios para mostrar.')
          else
            for (final entry
                in (report.byType.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value))))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.key),
                trailing: Text(
                  '${entry.value}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _Metric(this.label, this.value, this.icon);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 160,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  final List<String> labels;
  final List<double> values;
  final String Function(double) format;

  const _Bars({
    required this.labels,
    required this.values,
    required this.format,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);

    return SizedBox(
      height: 170,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(
                      child: Text(
                        values[i] == 0 ? '' : format(values[i]),
                        style: theme.textTheme.labelSmall,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: max == 0 ? 4 : 4 + 110 * (values[i] / max),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(labels[i], style: theme.textTheme.labelSmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

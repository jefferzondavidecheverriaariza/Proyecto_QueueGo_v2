import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/app_error.dart';
import '../core/utils/formatters.dart';
import '../models/admin_models.dart';
import '../models/central_company_settings.dart';
import '../models/courier_service.dart';
import '../models/service_request.dart';

class PdfReportEntry {
  final DateTime date;
  final String serviceName;
  final String status;
  final String pickupAddress;
  final String deliveryAddress;
  final double amount;
  final String? paymentMethod;
  final String? otherParty;

  const PdfReportEntry({
    required this.date,
    required this.serviceName,
    required this.status,
    required this.pickupAddress,
    required this.deliveryAddress,
    required this.amount,
    this.paymentMethod,
    this.otherParty,
  });

  factory PdfReportEntry.fromRequest(ServiceRequest request) => PdfReportEntry(
    date: request.createdAt,
    serviceName: request.serviceName ?? 'Servicio',
    status: request.status,
    pickupAddress: request.pickupAddress,
    deliveryAddress: request.deliveryAddress,
    amount: request.servicePrice,
    paymentMethod: request.paymentMethod,
  );

  factory PdfReportEntry.fromCourier(CourierService service) => PdfReportEntry(
    date: service.request.createdAt,
    serviceName: service.request.serviceName ?? 'Servicio',
    status: service.request.status,
    pickupAddress: service.request.pickupAddress,
    deliveryAddress: service.request.deliveryAddress,
    amount: service.request.servicePrice,
    paymentMethod: service.request.paymentMethod,
    otherParty: service.requesterName,
  );

  factory PdfReportEntry.fromAdmin(AdminService service) => PdfReportEntry(
    date: service.createdAt,
    serviceName: service.serviceName,
    status: service.status,
    pickupAddress: service.pickupAddress,
    deliveryAddress: service.deliveryAddress,
    amount: service.price,
    paymentMethod: service.paymentMethod,
    otherParty: [
      if (service.requesterName.isNotEmpty) service.requesterName,
      if (service.courierName?.isNotEmpty == true)
        'Repartidor: ${service.courierName}',
    ].join(' · '),
  );
}

class PdfDocumentService {
  PdfDocumentService._();

  static Future<DateTimeRange?> selectDateRange(BuildContext context) {
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day);
    final start = DateTime(today.year, today.month, 1);
    return showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: end,
      initialDateRange: DateTimeRange(start: start, end: end),
      helpText: 'Selecciona el periodo del reporte',
      saveText: 'Usar periodo',
    );
  }

  static bool containsDate(DateTime date, DateTimeRange range) {
    final local = date.toLocal();
    final start = DateTime(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final endExclusive = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
    ).add(const Duration(days: 1));
    return !local.isBefore(start) && local.isBefore(endExclusive);
  }

  static Future<void> promptAndShareServiceReport({
    required BuildContext context,
    required String title,
    required String ownerName,
    required List<PdfReportEntry> entries,
    Future<List<PdfReportEntry>> Function(
      DateTime start,
      DateTime endExclusive,
    )?
    loadEntries,
  }) async {
    final range = await selectDateRange(context);
    if (range == null || !context.mounted) return;

    final endExclusive = DateTime(
      range.end.year,
      range.end.month,
      range.end.day,
    ).add(const Duration(days: 1));
    final reportEntries = loadEntries == null
        ? entries
        : await loadEntries(range.start, endExclusive);
    if (!context.mounted) return;

    await shareServiceReport(
      title: title,
      ownerName: ownerName,
      range: range,
      entries: reportEntries,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF listo para guardar o compartir.')),
      );
    }
  }

  static Future<void> shareServiceReport({
    required String title,
    required String ownerName,
    required DateTimeRange range,
    required List<PdfReportEntry> entries,
  }) async {
    final sorted =
        entries.where((entry) => containsDate(entry.date, range)).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final completed = sorted.where(
      (entry) => entry.status == ServiceStatus.completado,
    );
    final cancelled = sorted.where(
      (entry) => entry.status == ServiceStatus.cancelado,
    );
    final amount = sorted
        .where((entry) => entry.status != ServiceStatus.cancelado)
        .fold<double>(0, (total, entry) => total + entry.amount);
    final document = pw.Document();
    final regular = pw.Font.helvetica();
    final bold = pw.Font.helveticaBold();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(34),
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Página ${context.pageNumber} de ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (_) => [
          pw.Text(
            'QueueGo',
            style: pw.TextStyle(
              color: PdfColors.deepPurple,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 5),
          pw.Text('Cuenta: $ownerName'),
          pw.Text('Periodo: ${_date(range.start)} - ${_date(range.end)}'),
          pw.Text('Generado: ${_date(DateTime.now())}'),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: const pw.BoxDecoration(color: PdfColors.grey200),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _summary('Servicios', '${sorted.length}'),
                _summary('Completados', '${completed.length}'),
                _summary('Cancelados', '${cancelled.length}'),
                _summary('Valor no cancelado', Formatters.cop(amount)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          if (sorted.isEmpty)
            pw.Text('No hay servicios en el periodo seleccionado.')
          else
            for (final entry in sorted) ...[
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 9),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: PdfColors.grey400),
                  ),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            entry.serviceName,
                            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                          ),
                        ),
                        pw.Text(ServiceStatus.label(entry.status)),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text('Fecha: ${_date(entry.date.toLocal())}'),
                    pw.Text('Recogida: ${entry.pickupAddress}'),
                    pw.Text('Entrega: ${entry.deliveryAddress}'),
                    if (entry.otherParty?.isNotEmpty == true)
                      pw.Text(entry.otherParty!),
                    if (entry.paymentMethod != null)
                      pw.Text(
                        'Pago: ${PaymentKinds.label(entry.paymentMethod)}',
                      ),
                    pw.Text('Valor: ${Formatters.cop(entry.amount)}'),
                  ],
                ),
              ),
            ],
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await document.save(),
      filename:
          '${_fileName(title)}_${_compactDate(range.start)}_${_compactDate(range.end)}.pdf',
    );
  }

  static Future<void> shareCourierCertificate(
    CourierCertificateData data,
  ) async {
    _validateCertificate(data);
    final company = data.company;
    final now = DateTime.now();
    final document = pw.Document();
    final regular = pw.Font.helvetica();
    final bold = pw.Font.helveticaBold();
    final idLabel = data.documentType?.trim().isNotEmpty == true
        ? data.documentType!.toUpperCase()
        : 'Documento';
    final period = data.firstCompletedAt == null
        ? 'los registros disponibles'
        : '${_date(data.firstCompletedAt!.toLocal())} al '
              '${_date(data.lastCompletedAt!.toLocal())}';

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        theme: pw.ThemeData.withFont(base: regular, bold: bold),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Align(
              alignment: pw.Alignment.center,
              child: pw.Text(
                company.legalName,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Center(child: pw.Text('NIT ${company.nit}')),
            if (company.address.isNotEmpty)
              pw.Center(child: pw.Text(company.address)),
            pw.SizedBox(height: 34),
            pw.Center(
              child: pw.Text(
                'CONSTANCIA DE PRESTACIÓN DE SERVICIOS',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 30),
            pw.Text(
              'La empresa ${company.legalName}, identificada con NIT '
              '${company.nit}, certifica que ${data.courierName}, '
              'identificado(a) con $idLabel No. ${data.documentNumber}, '
              'ha prestado servicios de domicilio en calidad de domiciliario '
              'independiente.',
              textAlign: pw.TextAlign.justify,
              style: const pw.TextStyle(fontSize: 12, lineSpacing: 5),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'De acuerdo con los registros disponibles, completó '
              '${data.completedCount} servicios en el periodo comprendido '
              'entre $period.',
              textAlign: pw.TextAlign.justify,
              style: const pw.TextStyle(fontSize: 12, lineSpacing: 5),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'La presente constancia se expide a solicitud del interesado '
              'y acredita la prestación de servicios registrada. No constituye '
              'certificación de una relación laboral.',
              textAlign: pw.TextAlign.justify,
              style: const pw.TextStyle(fontSize: 11, lineSpacing: 5),
            ),
            pw.SizedBox(height: 22),
            pw.Text('${company.city}, ${_date(now)}.'),
            pw.Spacer(),
            pw.Text('Atentamente,'),
            pw.SizedBox(height: 42),
            pw.Container(
              width: 240,
              decoration: const pw.BoxDecoration(
                border: pw.Border(top: pw.BorderSide()),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              company.signerName,
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(company.signerTitle),
            pw.Text(company.legalName),
            pw.Text('NIT ${company.nit}'),
            if (company.phone.isNotEmpty || company.email.isNotEmpty)
              pw.Text(
                [
                  if (company.phone.isNotEmpty) company.phone,
                  if (company.email.isNotEmpty) company.email,
                ].join(' · '),
              ),
          ],
        ),
      ),
    );

    await Printing.sharePdf(
      bytes: await document.save(),
      filename: 'constancia_domiciliario_${_fileName(data.courierName)}.pdf',
    );
  }

  static void _validateCertificate(CourierCertificateData data) {
    final company = data.company;
    if (data.courierName.trim().isEmpty ||
        (data.documentNumber ?? '').trim().isEmpty) {
      throw const AppException(
        'Completa el nombre y documento del repartidor en su perfil.',
      );
    }
    if (data.completedCount == 0) {
      throw const AppException(
        'Necesitas al menos un servicio completado para generar la constancia.',
      );
    }
    if (company.legalName.trim().isEmpty ||
        company.nit.trim().isEmpty ||
        company.city.trim().isEmpty ||
        company.signerName.trim().isEmpty ||
        company.signerTitle.trim().isEmpty) {
      throw const AppException(
        'Central debe completar razón social, NIT, ciudad y datos de firma.',
      );
    }
  }

  static pw.Widget _summary(String label, String value) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
      pw.SizedBox(height: 3),
      pw.Text(
        value,
        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
      ),
    ],
  );

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  static String _compactDate(DateTime date) =>
      '${date.year}${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  static String _fileName(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}

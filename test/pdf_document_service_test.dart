import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/services/pdf_document_service.dart';

void main() {
  test(
    'el rango del PDF incluye ambos días completos y excluye los vecinos',
    () {
      final range = DateTimeRange(
        start: DateTime(2026, 1, 10),
        end: DateTime(2026, 1, 20),
      );

      expect(
        PdfDocumentService.containsDate(DateTime(2026, 1, 9, 23, 59), range),
        isFalse,
      );
      expect(
        PdfDocumentService.containsDate(DateTime(2026, 1, 10), range),
        isTrue,
      );
      expect(
        PdfDocumentService.containsDate(DateTime(2026, 1, 20, 23, 59), range),
        isTrue,
      );
      expect(
        PdfDocumentService.containsDate(DateTime(2026, 1, 21), range),
        isFalse,
      );
    },
  );
}

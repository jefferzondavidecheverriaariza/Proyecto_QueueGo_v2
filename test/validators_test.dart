import 'package:flutter_test/flutter_test.dart';
import 'package:queuego/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('correo', () {
      expect(Validators.email('persona@correo.com'), isNull);
      expect(Validators.email('persona@'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });

    test('contraseña segura', () {
      expect(Validators.password('Abcdef12'), isNull);
      expect(Validators.password('abc'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
    });

    test('confirmación de contraseña', () {
      final validator = Validators.confirmPassword(() => 'Abcdef12');
      expect(validator('Abcdef12'), isNull);
      expect(validator('Otra1234'), isNotNull);
    });

    test('teléfono y documento', () {
      expect(Validators.phone('3001234567'), isNull);
      expect(Validators.phone('300 123'), isNotNull);
      expect(Validators.documentNumber('1065123456'), isNull);
      expect(Validators.documentNumber('12ab'), isNotNull);
    });
  });
}

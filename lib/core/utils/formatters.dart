/// Formato de moneda y fechas sin dependencias externas.
class Formatters {
  Formatters._();

  /// 12000 -> $12.000
  static String cop(num value) {
    final negative = value < 0;
    final digits = value.abs().round().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }

    return '${negative ? '-' : ''}\$${buffer.toString()}';
  }

  static String km(double value) => '${value.toStringAsFixed(1)} km';

  static String minutes(int value) {
    if (value < 60) return '$value min';
    final h = value ~/ 60;
    final m = value % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  static String date(DateTime value) {
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}';
  }

  static String dateTime(DateTime value) {
    final d = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final hour12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final suffix = d.hour >= 12 ? 'p. m.' : 'a. m.';
    return '${date(d)} ${two(hour12)}:${two(d.minute)} $suffix';
  }
}

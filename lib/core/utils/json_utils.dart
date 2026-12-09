/// Utilidades para leer las respuestas JSON de las funciones RPC de Supabase.
class JsonUtils {
  JsonUtils._();

  static Map<String, dynamic> asMap(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    if (value is List && value.isNotEmpty && value.first is Map) {
      return Map<String, dynamic>.from(value.first as Map);
    }
    return <String, dynamic>{};
  }

  static List<Map<String, dynamic>> asList(Object? value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static double number(Object? value, [double fallback = 0]) =>
      (value as num?)?.toDouble() ?? fallback;

  static int integer(Object? value, [int fallback = 0]) =>
      (value as num?)?.toInt() ?? fallback;

  static DateTime? date(Object? value) =>
      value == null ? null : DateTime.tryParse(value.toString());
}

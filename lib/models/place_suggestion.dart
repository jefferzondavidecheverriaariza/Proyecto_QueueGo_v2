/// Sugerencia de dirección o lugar (resultado del buscador).
class PlaceSuggestion {
  final String title;
  final String? subtitle;
  final double latitude;
  final double longitude;

  const PlaceSuggestion({
    required this.title,
    this.subtitle,
    required this.latitude,
    required this.longitude,
  });

  /// Texto que se escribe en el campo al elegir la sugerencia.
  String get label =>
      (subtitle == null || subtitle!.isEmpty) ? title : '$title, $subtitle';
}

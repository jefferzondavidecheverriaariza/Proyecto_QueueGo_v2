import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import '../core/utils/app_error.dart';
import '../models/place_suggestion.dart';

/// Abstracción del buscador de direcciones (DIP): se puede cambiar por Google
/// Places u otro proveedor sin tocar las pantallas.
abstract class PlaceSearchService {
  Future<List<PlaceSuggestion>> search(
    String query, {
    double? nearLatitude,
    double? nearLongitude,
  });

  /// Dirección legible de unas coordenadas (null si no se encuentra).
  Future<String?> reverse(double latitude, double longitude);
}

/// Implementación con Photon (datos de OpenStreetMap). No necesita clave.
/// Pensada para buscar mientras se escribe; hay que usarla con pausa
/// (debounce) para respetar el uso justo del servicio público.
class PhotonPlaceSearchService implements PlaceSearchService {
  static const String _host = 'photon.komoot.io';

  /// Caja de Colombia (minLon,minLat,maxLon,maxLat) para no mostrar otros países.
  static const String _colombiaBox = '-79.1,-4.3,-66.8,13.5';
  static const double _searchRadiusKm = 25;
  static const double _earthRadiusKm = 6371;

  static const Map<String, String> _headers = {
    'User-Agent': 'QueueGo/1.0 (proyecto academico)',
    'Accept': 'application/json',
  };

  final http.Client _client;

  PhotonPlaceSearchService({http.Client? client})
    : _client = client ?? http.Client();

  /// Prepara lo que escribe el usuario ("calle 9 número 16-111" -> "calle 9 16-111").
  static String normalize(String query) {
    var text = query.toLowerCase();
    text = text.replaceAll(
      RegExp(r'\bn[úu]mero\b|\bn[º°]\s*|\bno\.\s*|#'),
      ' ',
    );
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  @override
  Future<List<PlaceSuggestion>> search(
    String query, {
    double? nearLatitude,
    double? nearLongitude,
  }) async {
    final text = normalize(query);
    if (text.length < 3) return const [];

    final hasNearPoint = nearLatitude != null && nearLongitude != null;
    final params = <String, String>{
      'q': text,
      'limit': '20',
      'bbox': hasNearPoint
          ? _searchBox(nearLatitude, nearLongitude)
          : _colombiaBox,
      if (nearLatitude != null) 'lat': nearLatitude.toString(),
      if (nearLongitude != null) 'lon': nearLongitude.toString(),
    };

    try {
      final response = await _client
          .get(Uri.https(_host, '/api/', params), headers: _headers)
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200) {
        throw const AppException('No pudimos buscar direcciones ahora.');
      }

      final suggestions = parse(jsonDecode(utf8.decode(response.bodyBytes)));
      if (!hasNearPoint) return suggestions;

      return suggestions
          .where(
            (suggestion) =>
                _distanceKm(
                  nearLatitude,
                  nearLongitude,
                  suggestion.latitude,
                  suggestion.longitude,
                ) <=
                _searchRadiusKm,
          )
          .toList();
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(
        'No pudimos buscar direcciones. Revisa tu conexión.',
      );
    }
  }

  static String _searchBox(double latitude, double longitude) {
    final latitudeDelta = _searchRadiusKm / 111.32;
    final longitudeScale = math.cos(latitude * math.pi / 180).abs();
    final longitudeDelta = _searchRadiusKm / (111.32 * longitudeScale);
    return [
      longitude - longitudeDelta,
      latitude - latitudeDelta,
      longitude + longitudeDelta,
      latitude + latitudeDelta,
    ].map((coordinate) => coordinate.toStringAsFixed(5)).join(',');
  }

  static double _distanceKm(
    double latitude1,
    double longitude1,
    double latitude2,
    double longitude2,
  ) {
    final latitudeDelta = (latitude2 - latitude1) * math.pi / 180;
    final longitudeDelta = (longitude2 - longitude1) * math.pi / 180;
    final a =
        math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
        math.cos(latitude1 * math.pi / 180) *
            math.cos(latitude2 * math.pi / 180) *
            math.sin(longitudeDelta / 2) *
            math.sin(longitudeDelta / 2);
    return _earthRadiusKm * 2 * math.asin(math.sqrt(a));
  }

  @override
  Future<String?> reverse(double latitude, double longitude) async {
    try {
      final response = await _client
          .get(
            Uri.https(_host, '/reverse', {
              'lat': latitude.toString(),
              'lon': longitude.toString(),
              'limit': '1',
            }),
            headers: _headers,
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200) return null;

      final list = parse(jsonDecode(utf8.decode(response.bodyBytes)));
      return list.isEmpty ? null : list.first.label;
    } catch (_) {
      return null;
    }
  }

  /// Convierte la respuesta GeoJSON de Photon en sugerencias (público para pruebas).
  static List<PlaceSuggestion> parse(Object? json) {
    if (json is! Map) return const [];

    final features = json['features'];
    if (features is! List) return const [];

    final seen = <String>{};
    final result = <PlaceSuggestion>[];

    for (final feature in features) {
      if (feature is! Map) continue;

      final geometry = feature['geometry'];
      final props = feature['properties'];
      if (geometry is! Map || props is! Map) continue;

      final coords = geometry['coordinates'];
      if (coords is! List || coords.length < 2) continue;

      final longitude = (coords[0] as num).toDouble();
      final latitude = (coords[1] as num).toDouble();

      String? read(String key) {
        final value = props[key];
        return (value is String && value.trim().isNotEmpty)
            ? value.trim()
            : null;
      }

      final name = read('name');
      final street = read('street');
      final number = read('housenumber');
      final area = read('district') ?? read('locality');
      final city = read('city') ?? read('county');

      final streetLine = street == null
          ? null
          : (number == null ? street : '$street # $number');

      String title;
      final details = <String>[];

      if (name != null && name != street) {
        // Lugar (negocio, barrio, punto de interés)
        title = name;
        if (streetLine != null) details.add(streetLine);
      } else if (streetLine != null) {
        title = streetLine;
      } else {
        continue;
      }

      for (final part in [area, city]) {
        if (part != null && part != title && !details.contains(part)) {
          details.add(part);
        }
      }

      final suggestion = PlaceSuggestion(
        title: title,
        subtitle: details.isEmpty ? null : details.join(', '),
        latitude: latitude,
        longitude: longitude,
      );

      if (seen.add(suggestion.label.toLowerCase())) {
        result.add(suggestion);
      }
    }

    return result;
  }
}

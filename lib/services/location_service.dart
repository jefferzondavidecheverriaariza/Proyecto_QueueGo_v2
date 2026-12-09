import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';

import '../core/constants/app_constants.dart';
import '../core/utils/app_error.dart';
import 'permission_service.dart';

class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);
}

/// Responsabilidad única: GPS y geocodificación.
class LocationService {
  const LocationService();

  /// Ubicación actual. Solicita el permiso en el momento de usarla.
  /// Cualquier falla del GPS se traduce a un mensaje claro para el usuario.
  Future<GeoPoint> currentPosition() async {
    LocationPermission permission;

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        throw const AppException(
          'Activa el GPS del teléfono para usar tu ubicación.',
        );
      }

      permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
    } on AppException {
      rethrow;
    } catch (_) {
      throw const AppException(
        'No pudimos acceder al GPS. Revisa los permisos de ubicación de la app.',
      );
    }

    if (permission == LocationPermission.deniedForever) {
      throw const AppPermissionException(
        'El permiso de ubicación está bloqueado. Actívalo en los ajustes del teléfono.',
        permanent: true,
      );
    }

    if (permission == LocationPermission.denied) {
      throw const AppPermissionException(
        'Necesitamos tu ubicación para continuar.',
      );
    }

    try {
      // Precisión media: suficiente para una dirección y mucho más rápida
      // (sobre todo dentro de edificios).
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );

      return GeoPoint(position.latitude, position.longitude);
    } catch (_) {
      // Si no hubo señal a tiempo, se usa la última ubicación conocida.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return GeoPoint(last.latitude, last.longitude);
      } catch (_) {
        // Se continúa con el mensaje de abajo.
      }

      throw const AppException(
        'No pudimos obtener tu ubicación. Prueba en un lugar abierto o ubícala en el mapa.',
      );
    }
  }

  /// Convierte una dirección escrita en coordenadas.
  Future<GeoPoint> geocode(String address) async {
    final text = address.trim();
    final query = text.toLowerCase().contains('colombia')
        ? text
        : '$text, ${AppConstants.defaultCitySuffix}';

    try {
      final results = await geocoding.Geocoding().locationFromAddress(query);
      if (results.isEmpty) throw StateError('sin resultados');
      return GeoPoint(results.first.latitude, results.first.longitude);
    } catch (_) {
      throw const AppException(
        'No pudimos ubicar esa dirección. Revisa que esté bien escrita.',
      );
    }
  }

  /// Dirección legible para unas coordenadas (null si no se encuentra).
  Future<String?> addressFor(GeoPoint point) async {
    try {
      final places = await geocoding.Geocoding().placemarkFromCoordinates(
        point.latitude,
        point.longitude,
      );
      if (places.isEmpty) return null;

      final p = places.first;

      final skip = <String>{
        'colombia',
        (p.administrativeArea ?? '').trim().toLowerCase(),
      };

      final seen = <String>{};
      final parts = <String>[];

      for (final chunk in [p.street, p.subLocality, p.locality]) {
        for (final piece in (chunk ?? '').split(',')) {
          final text = piece.trim();
          final key = text.toLowerCase();

          if (text.isEmpty || skip.contains(key)) continue;
          if (seen.add(key)) parts.add(text);
        }
      }

      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null;
    }
  }
}

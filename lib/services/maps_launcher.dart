import 'package:url_launcher/url_launcher.dart';

import '../core/utils/app_error.dart';

/// Abre la navegación (Google Maps u otra app) hacia unas coordenadas.
class MapsLauncher {
  const MapsLauncher();

  Future<void> navigateTo(double latitude, double longitude) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
    );

    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok) {
      throw const AppException('No pudimos abrir la aplicación de mapas.');
    }
  }

  Future<void> call(String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok) {
      throw const AppException('No pudimos abrir el marcador del teléfono.');
    }
  }
}

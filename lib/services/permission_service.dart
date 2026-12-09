import 'package:permission_handler/permission_handler.dart';

import '../core/utils/app_error.dart';

/// Se lanza cuando el usuario no concede un permiso necesario.
class AppPermissionException extends AppException {
  /// true = el usuario marcó "No volver a preguntar": hay que ir a Ajustes.
  final bool permanent;

  const AppPermissionException(super.message, {this.permanent = false});
}

/// Único lugar donde se piden permisos del sistema (solo cuando se necesitan).
class PermissionService {
  const PermissionService();

  Future<void> ensureCamera() async {
    var status = await Permission.camera.status;

    if (status.isGranted) return;

    if (status.isPermanentlyDenied) {
      throw const AppPermissionException(
        'El permiso de cámara está bloqueado. Actívalo en los ajustes del teléfono.',
        permanent: true,
      );
    }

    status = await Permission.camera.request();

    if (status.isGranted) return;

    throw AppPermissionException(
      status.isPermanentlyDenied
          ? 'El permiso de cámara está bloqueado. Actívalo en los ajustes del teléfono.'
          : 'Necesitamos la cámara para tomar la foto.',
      permanent: status.isPermanentlyDenied,
    );
  }

  Future<bool> openSettings() => openAppSettings();
}

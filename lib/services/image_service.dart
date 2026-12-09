import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import 'permission_service.dart';

class PickedImage {
  final Uint8List bytes;
  final String contentType;

  const PickedImage(this.bytes, this.contentType);
}

/// Seleccionar o tomar fotos. La galería usa el selector del sistema
/// (no requiere permiso); la cámara sí pide permiso antes de abrirse.
class ImageService {
  final ImagePicker _picker;
  final PermissionService _permissions;

  ImageService({
    ImagePicker? picker,
    PermissionService permissions = const PermissionService(),
  })  : _picker = picker ?? ImagePicker(),
        _permissions = permissions;

  Future<PickedImage?> pick({required bool fromCamera}) async {
    if (fromCamera) {
      await _permissions.ensureCamera();
    }

    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 80,
    );

    if (file == null) return null;

    final bytes = await file.readAsBytes();
    final lower = file.path.toLowerCase();
    final type = lower.endsWith('.png') ? 'image/png' : 'image/jpeg';

    return PickedImage(bytes, type);
  }
}

import '../constants/app_constants.dart';

/// Validaciones de formularios (mejoran la UX; el backend valida de nuevo).
class Validators {
  Validators._();

  static String? required(String? value, [String field = 'Este campo']) {
    if (value == null || value.trim().isEmpty) {
      return '$field es obligatorio.';
    }
    return null;
  }

  static String? email(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'El correo es obligatorio.';
    final regex = RegExp(r'^[\w.+\-]+@[\w\-]+(\.[\w\-]+)+$');
    if (!regex.hasMatch(text)) return 'Ingresa un correo válido.';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'La contraseña es obligatoria.';
    if (text.length < AppConstants.minPasswordLength) {
      return 'Mínimo ${AppConstants.minPasswordLength} caracteres.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(text) ||
        !RegExp(r'\d').hasMatch(text)) {
      return 'Debe incluir letras y números.';
    }
    return null;
  }

  static String? Function(String?) confirmPassword(String Function() original) {
    return (value) {
      if (value == null || value.isEmpty) return 'Confirma la contraseña.';
      if (value != original()) return 'Las contraseñas no coinciden.';
      return null;
    };
  }

  static String? phone(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'El teléfono es obligatorio.';
    if (!RegExp(r'^\d{10}$').hasMatch(text)) {
      return 'Ingresa 10 dígitos, sin espacios.';
    }
    return null;
  }

  static String? documentNumber(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'El documento es obligatorio.';
    if (!RegExp(r'^\d{5,12}$').hasMatch(text)) {
      return 'Ingresa solo números (5 a 12 dígitos).';
    }
    return null;
  }
}

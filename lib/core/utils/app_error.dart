import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Error de negocio con mensaje ya listo para mostrar al usuario.
class AppException implements Exception {
  final String message;

  const AppException(this.message);

  @override
  String toString() => message;
}

/// Convierte cualquier error técnico en un mensaje amigable.
/// Nunca expone PostgrestException, tokens ni detalles internos.
class ErrorMapper {
  ErrorMapper._();

  static const String generic =
      'Estamos teniendo problemas para completar la operación.';

  static String friendly(Object error) {
    if (kDebugMode) {
      // Solo en desarrollo (modo debug): aparece en la consola de `flutter run`
      // para poder diagnosticar. En producción nunca se imprime ni se muestra.
      debugPrint('[QueueGo] ${error.runtimeType}: $error');
    }

    if (error is AppException) {
      return error.message;
    }

    if (error is AuthException) {
      final text = error.message.toLowerCase();

      if (text.contains('invalid login credentials')) {
        return 'Correo o contraseña incorrectos.';
      }
      if (text.contains('email not confirmed')) {
        return 'Debes confirmar tu correo antes de iniciar sesión.';
      }
      if (text.contains('already registered') ||
          text.contains('already been registered')) {
        return 'Este correo ya está registrado.';
      }
      if (text.contains('password') && text.contains('weak')) {
        return 'La contraseña es muy débil. Usa una más segura.';
      }
      if (text.contains('rate limit') || text.contains('too many')) {
        return 'Demasiados intentos. Espera un momento e inténtalo de nuevo.';
      }
      if (text.contains('same password') || text.contains('different from')) {
        return 'La nueva contraseña debe ser diferente a la actual.';
      }
      return 'No fue posible validar tus credenciales.';
    }

    if (error is PostgrestException) {
      // P0001 = mensajes de reglas de negocio escritos por nosotros en las
      // funciones de la base de datos (ya vienen en lenguaje para el usuario).
      if (error.code == 'P0001' && error.message.trim().isNotEmpty) {
        return error.message.trim();
      }
      if (error.code == '42501') {
        return 'No tienes permiso para realizar esta acción.';
      }
      return generic;
    }

    return generic;
  }
}

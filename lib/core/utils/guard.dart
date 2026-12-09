import 'app_error.dart';

/// Ejecuta una operación y traduce cualquier error técnico a un mensaje amigable.
Future<T> guarded<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on AppException {
    rethrow;
  } catch (e) {
    throw AppException(ErrorMapper.friendly(e));
  }
}

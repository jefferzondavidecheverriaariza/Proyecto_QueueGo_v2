import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/app_constants.dart';

enum AuthEventType { signedIn, signedOut, passwordRecovery }

class AuthStatus {
  final AuthEventType type;
  final String? userId;

  const AuthStatus(this.type, this.userId);
}

/// Contrato de autenticación (DIP): la app depende de esta abstracción.
abstract class AuthRepository {
  String? get currentUserId;
  String? get currentEmail;
  DateTime? get lastSignInAt;
  Stream<AuthStatus> get authChanges;

  Future<void> signIn({required String email, required String password});

  /// Devuelve true si Supabase inició sesión de inmediato
  /// (false cuando exige confirmar el correo antes).
  Future<bool> signUp({
    required String email,
    required String password,
    required Map<String, dynamic> metadata,
  });

  Future<void> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> updatePassword(String newPassword);
  Future<void> signOut({bool allDevices = false});
}

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _client;

  SupabaseAuthRepository(this._client);

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  String? get currentEmail => _client.auth.currentUser?.email;

  @override
  DateTime? get lastSignInAt {
    final raw = _client.auth.currentUser?.lastSignInAt;
    return raw == null ? null : DateTime.tryParse(raw);
  }

  @override
  Stream<AuthStatus> get authChanges {
    return _client.auth.onAuthStateChange.map((state) {
      switch (state.event) {
        case AuthChangeEvent.passwordRecovery:
          return AuthStatus(
            AuthEventType.passwordRecovery,
            state.session?.user.id,
          );
        case AuthChangeEvent.signedOut:
          return const AuthStatus(AuthEventType.signedOut, null);
        default:
          final userId = state.session?.user.id;
          return userId == null
              ? const AuthStatus(AuthEventType.signedOut, null)
              : AuthStatus(AuthEventType.signedIn, userId);
      }
    });
  }

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required Map<String, dynamic> metadata,
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: metadata,
      emailRedirectTo: AppConstants.authRedirectUrl,
    );
    return response.session != null;
  }

  @override
  Future<void> signInWithGoogle() async {
    await _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: AppConstants.authRedirectUrl,
    );
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: AppConstants.authRedirectUrl,
    );
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  @override
  Future<void> signOut({bool allDevices = false}) async {
    await _client.auth.signOut(
      scope: allDevices ? SignOutScope.global : SignOutScope.local,
    );
  }
}

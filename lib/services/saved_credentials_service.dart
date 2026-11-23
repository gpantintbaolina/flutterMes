import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Guarda las credenciales de login de forma cifrada (Keystore en Android,
/// Keychain en iOS) para no tener que volver a escribirlas.
///
/// Se usa almacenamiento seguro (y no SharedPreferences) porque la contraseña
/// no debe quedar en texto plano en el dispositivo. Además, al estar separado
/// de SharedPreferences, no se borra al cerrar sesión.
class SavedCredentialsService {
  SavedCredentialsService._();
  static final SavedCredentialsService instance = SavedCredentialsService._();

  static const _keyEmail = 'saved_login_email';
  static const _keyPassword = 'saved_login_password';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<({String email, String password})?> read() async {
    try {
      final email = await _storage.read(key: _keyEmail);
      final password = await _storage.read(key: _keyPassword);
      if (email == null || email.isEmpty || password == null) return null;
      return (email: email, password: password);
    } catch (_) {
      // Si el almacén está corrupto (p.ej. tras restaurar backup) lo limpiamos.
      await clear();
      return null;
    }
  }

  Future<void> save({required String email, required String password}) async {
    try {
      await _storage.write(key: _keyEmail, value: email);
      await _storage.write(key: _keyPassword, value: password);
    } catch (_) {}
  }

  Future<void> clear() async {
    try {
      await _storage.delete(key: _keyEmail);
      await _storage.delete(key: _keyPassword);
    } catch (_) {}
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// OAuth tokens from essdee_attendance.api.verify_otp / refresh_access_token.
class AuthTokens {
  final String accessToken;
  final String refreshToken;

  const AuthTokens({required this.accessToken, required this.refreshToken});

  factory AuthTokens.fromJson(Map<String, dynamic> json) => AuthTokens(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
      );
}

/// Where the tokens live between restarts (Keychain / Keystore / encrypted web storage).
abstract class TokenStore {
  Future<AuthTokens?> read();
  Future<void> write(AuthTokens? tokens); // null -> delete
}

class SecureTokenStore implements TokenStore {
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  final FlutterSecureStorage _storage;

  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  /// Unreadable storage (e.g. a broken Android Keystore after a phone transfer)
  /// is wiped, so the employee logs in again instead of the app freezing.
  @override
  Future<AuthTokens?> read() async {
    try {
      final access = await _storage.read(key: _accessKey);
      final refresh = await _storage.read(key: _refreshKey);
      if (access == null || refresh == null) return null;
      return AuthTokens(accessToken: access, refreshToken: refresh);
    } catch (e) {
      debugPrint('Saved login could not be read, logging out: $e');
      await _storage.deleteAll().catchError((Object _) {});
      return null;
    }
  }

  @override
  Future<void> write(AuthTokens? tokens) async {
    if (tokens == null) {
      await _storage.delete(key: _accessKey);
      await _storage.delete(key: _refreshKey);
      return;
    }
    await _storage.write(key: _accessKey, value: tokens.accessToken);
    await _storage.write(key: _refreshKey, value: tokens.refreshToken);
  }
}

class MemoryTokenStore implements TokenStore {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> write(AuthTokens? tokens) async => this.tokens = tokens;
}

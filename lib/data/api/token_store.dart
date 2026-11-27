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

/// Where the tokens live between app restarts.
///  - the app uses [SecureTokenStore] (Keychain / Keystore / encrypted web storage)
///  - tests use [MemoryTokenStore]
abstract class TokenStore {
  Future<AuthTokens?> read();
  Future<void> write(AuthTokens? tokens); // null -> delete
}

class SecureTokenStore implements TokenStore {
  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  final FlutterSecureStorage _storage;

  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  @override
  Future<AuthTokens?> read() async {
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    if (access == null || refresh == null) return null;
    return AuthTokens(accessToken: access, refreshToken: refresh);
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

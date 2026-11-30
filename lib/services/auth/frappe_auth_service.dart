import '../core/api_client.dart';
import '../core/token_store.dart';
import 'auth_service.dart';

/// Real backend login (essdee_attendance.api).
class FrappeAuthService implements AuthService {
  final ApiClient _api;

  /// Development logins: dev mobile (00000, 00001, ...) -> that user's API
  /// token. Mobile + OTP [devOtp] skips SMS and the session; the token is
  /// what identifies the user to the server. Empty in normal builds.
  final Map<String, String> devUsers;
  static const devOtp = '0000';
  static final devMobilePattern = RegExp(r'^0{4}[0-9]$');

  /// "00000=key:secret;00001=key:secret" (DEV_USERS in dev_config.json).
  static Map<String, String> parseDevUsers(String text) => {
        for (final pair in text.split(';').where((p) => p.contains('=')))
          pair.substring(0, pair.indexOf('=')): pair.substring(pair.indexOf('=') + 1),
      };

  bool _isDevSession = false;

  /// Backend creates a "Mobile Login Attempts" doc for every OTP.
  /// verify_otp needs its name, so we keep it between the 2 screens.
  String? _attemptId;

  FrappeAuthService(this._api, {this.devUsers = const {}});

  bool _isDevLogin(String mobileNo) => devUsers.containsKey(mobileNo);

  /// The backend answers 200 OK even on failure and puts
  /// {"status": 500, "err_message": "..."} inside `message`.
  static Map<String, dynamic> _checkStatus(dynamic response) {
    final body = response as Map<String, dynamic>;
    if (body['status'] != 200) {
      throw ApiException(body['err_message'] as String? ?? 'Login failed');
    }
    return body;
  }

  /// POST /api/method/essdee_attendance.api.send_otp  (allow_guest)
  @override
  Future<void> sendOtp(String mobileNo) async {
    if (_isDevLogin(mobileNo)) return;
    final body = _checkStatus(
      await _api.post('essdee_attendance.api.send_otp', {'mobile_no': mobileNo}),
    );
    final attemptId = body['attempt_id'];
    if (attemptId is! String) throw const ApiException("Couldn't send the OTP. Please try again.");
    _attemptId = attemptId;
  }

  /// POST /api/method/essdee_attendance.api.verify_otp  (allow_guest)
  /// -> access + refresh token, saved for every later request.
  @override
  Future<void> verifyOtp(String mobileNo, String otp) async {
    if (_isDevLogin(mobileNo)) {
      if (otp != devOtp) throw const ApiException('OTP is Incorrect');
      _api.setApiToken(devUsers[mobileNo]);
      _isDevSession = true;
      return;
    }
    final attemptId = _attemptId;
    if (attemptId == null) throw const ApiException('Please request an OTP first');
    final body = _checkStatus(await _api.post('essdee_attendance.api.verify_otp', {
      'mobile_no': mobileNo,
      'otp': otp,
      'attempt_id': attemptId,
    }));
    await _api.saveTokens(AuthTokens.fromJson(body));
    _attemptId = null;
  }

  /// Saved tokens -> logged in, without asking the server, so the app opens
  /// at once even when the server is slow or unreachable. Expired or revoked
  /// tokens are caught by the first request (refresh, then onSessionExpired).
  @override
  Future<bool> get isLoggedIn async => _isDevSession || _api.hasTokens;

  /// POST essdee_attendance.api.logout_mobile_app -> server revokes the tokens.
  @override
  Future<void> logout() async {
    if (_isDevSession) {
      _api.setApiToken(null); // token login has no server session to end
      _isDevSession = false;
      return;
    }
    await _api.revokeTokens();
  }
}

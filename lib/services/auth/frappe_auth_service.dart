import 'dart:convert';

import '../core/api_client.dart';
import '../core/token_store.dart';
import 'auth_service.dart';

class FrappeAuthService implements AuthService {
  final ApiClient _api;

  /// Development logins: mobile -> API token; OTP [devOtp] skips SMS. Empty in normal builds.
  final Map<String, String> devUsers;
  static const devOtp = '0000';
  static final devMobilePattern = RegExp(r'^0{4}[0-9]$');

  /// "00000=key:secret;00001=key:secret" (DEV_USERS in dev_config.json).
  static Map<String, String> parseDevUsers(String text) => {
        for (final pair in text.split(';').where((p) => p.contains('=')))
          pair.substring(0, pair.indexOf('=')): pair.substring(pair.indexOf('=') + 1),
      };

  bool _isDevSession = false;

  /// verify_otp needs the "Mobile Login Attempts" doc name created by send_otp.
  String? _attemptId;

  FrappeAuthService(this._api, {this.devUsers = const {}});

  bool _isDevLogin(String mobileNo) => devUsers.containsKey(mobileNo);

  /// The backend answers 200 OK even on failure, with {"status": 500, "err_message"} in `message`.
  static Map<String, dynamic> _checkStatus(dynamic response) {
    final body = response as Map<String, dynamic>;
    if (body['status'] != 200) {
      throw ApiException(body['err_message'] as String? ?? 'Login failed');
    }
    return body;
  }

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
      if (_api.device != null) 'device_info': jsonEncode(_api.device!.info),
    }));
    await _api.saveTokens(AuthTokens.fromJson(body));
    _attemptId = null;
  }

  /// Trusts saved tokens so the app opens offline; the first request catches expired ones.
  @override
  Future<bool> get isLoggedIn async => _isDevSession || _api.hasTokens;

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

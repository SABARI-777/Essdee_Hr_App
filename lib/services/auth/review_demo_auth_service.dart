import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/hr_storage.dart';
import 'auth_service.dart';

/// Server login plus one reserved demo login for App Store / Play review.
///
/// [mobileNo] + [otp] never reach the server: they switch the app to the
/// offline sample data ([isActive] = true) until logout. Every other number
/// goes to [server] as usual. The choice is saved, so a restart stays in demo.
class ReviewDemoAuthService implements AuthService {
  static const mobileNo = '9999999999';
  static const otp = '1234';
  static const _storageKey = 'essdee_hr.review_demo';

  final AuthService server;
  final HrStorage _storage;

  /// True while the demo login is in use (main.dart picks sample data).
  final ValueNotifier<bool> isActive;

  ReviewDemoAuthService(this.server, this._storage)
      : isActive = ValueNotifier(_storage.read(_storageKey) == 'true');

  @override
  Future<void> sendOtp(String mobileNo) async {
    if (mobileNo == ReviewDemoAuthService.mobileNo) return;
    await server.sendOtp(mobileNo);
  }

  @override
  Future<void> verifyOtp(String mobileNo, String otp) async {
    if (mobileNo != ReviewDemoAuthService.mobileNo) return server.verifyOtp(mobileNo, otp);
    if (otp != ReviewDemoAuthService.otp) throw const ApiException('OTP is Incorrect');
    await _setActive(true);
  }

  @override
  Future<bool> get isLoggedIn async => isActive.value || await server.isLoggedIn;

  @override
  Future<void> logout() async {
    if (isActive.value) return _setActive(false);
    await server.logout();
  }

  Future<void> _setActive(bool active) async {
    await _storage.write(_storageKey, active ? 'true' : null);
    isActive.value = active;
  }
}

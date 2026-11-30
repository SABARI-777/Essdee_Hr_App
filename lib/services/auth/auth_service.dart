/// Login with mobile number + OTP.
abstract interface class AuthService {
  /// Sends an OTP to [mobileNo] (10 digits, no country code).
  Future<void> sendOtp(String mobileNo);

  /// Checks the OTP. On success the server returns OAuth tokens.
  Future<void> verifyOtp(String mobileNo, String otp);

  /// True when a saved session is still valid (skip the login screen).
  Future<bool> get isLoggedIn;

  Future<void> logout();
}

/// Sample mode: any 10-digit number and any OTP work.
class SampleAuthService implements AuthService {
  const SampleAuthService();

  @override
  Future<void> sendOtp(String mobileNo) async {}

  @override
  Future<void> verifyOtp(String mobileNo, String otp) async {}

  @override
  Future<bool> get isLoggedIn async => false;

  @override
  Future<void> logout() async {}
}

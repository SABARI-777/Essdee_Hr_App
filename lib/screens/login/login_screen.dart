import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/core/service_providers.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';
import 'widgets/auth_layout.dart';
import 'widgets/phone_number_field.dart';

class EssdeeLoginScreen extends ConsumerStatefulWidget {
  final String initialPhoneNumber;

  /// Why the user was logged out, e.g. HR made this device inactive.
  final String? notice;

  const EssdeeLoginScreen({
    super.key,
    this.initialPhoneNumber = '',
    this.notice,
  });

  @override
  ConsumerState<EssdeeLoginScreen> createState() => _EssdeeLoginScreenState();
}

class _EssdeeLoginScreenState extends ConsumerState<EssdeeLoginScreen> {
  bool _sending = false;
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;
  String? _phoneError;

  static const _countryCode = '+91'; // the only country the backend supports

  @override
  void initState() {
    super.initState();
    var phoneText = widget.initialPhoneNumber.trim();
    if (phoneText.startsWith(_countryCode)) phoneText = phoneText.substring(_countryCode.length).trim();
    _phoneController = TextEditingController(text: phoneText);
    final notice = widget.notice;
    if (notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showNotice(context, 'Logged out', notice);
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\s+'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number';
    }
    if (ref.read(acceptsDevNumbersProvider) && FrappeAuthService.devMobilePattern.hasMatch(digits)) return null;
    if (!RegExp(r'^[0-9]{10}$').hasMatch(digits)) {
      return 'Please enter a valid 10-digit mobile number';
    }
    return null;
  }

  void _clearValidationOnTouch() {
    if (_phoneError != null) {
      setState(() {
        _phoneError = null;
      });
    }
  }

  Future<void> _onSendOtp() async {
    final error = _validatePhone(_phoneController.text);
    setState(() {
      _phoneError = error;
    });

    if (!(_formKey.currentState?.validate() ?? false) || error != null) {
      return;
    }

    final digits = _phoneController.text.replaceAll(RegExp(r'\s+'), '');
    final fullPhone = '$_countryCode $digits';

    setState(() => _sending = true);
    try {
      await ref.read(authServiceProvider).sendOtp(digits);
    } catch (e) {
      // Any failure (not just a server reply) shows under the field; the button never stays stuck.
      if (mounted) setState(() => _phoneError = readableError(e, "Couldn't send the OTP. Please try again."));
      return;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (mounted) context.go('/otp-verification', extra: fullPhone);
  }

  void _onPhoneChanged(String value) {
    if (_phoneError != null) {
      setState(() {
        _phoneError = _validatePhone(value);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageScaffold(
      onTapDown: _clearValidationOnTouch,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AuthHeader(
              subtitle: AuthSubtitleText('Enter your registered mobile number to continue'),
            ),
            const SizedBox(height: 32),
            AuthCard(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
              children: [
                PhoneNumberField(
                  countryCode: _countryCode,
                  controller: _phoneController,
                  hasError: _phoneError != null,
                  validator: _validatePhone,
                  onChanged: _onPhoneChanged,
                ),
                if (_phoneError != null) ...[
                  const SizedBox(height: 6),
                  AuthFieldError(message: _phoneError!),
                ],
                const SizedBox(height: 16),
                AuthActionButton(label: 'Send OTP', busy: _sending, onPressed: _onSendOtp),
                const SizedBox(height: 14),
                const SmsNotice(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

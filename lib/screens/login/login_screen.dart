import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';
import '../../data/auth_repository.dart';
import '../../providers/hr_providers.dart';

class EssdeeLoginScreen extends ConsumerStatefulWidget {
  final String initialPhoneNumber;

  const EssdeeLoginScreen({
    super.key,
    this.initialPhoneNumber = '',
  });

  @override
  ConsumerState<EssdeeLoginScreen> createState() => _EssdeeLoginScreenState();
}

class _EssdeeLoginScreenState extends ConsumerState<EssdeeLoginScreen> {
  bool _sending = false; // true while waiting for the server
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;
  late String _selectedCountryCode;
  String? _phoneError;

  static const List<String> _countryCodes = ['+91', '+1', '+44', '+971'];

  @override
  void initState() {
    super.initState();
    _selectedCountryCode = '+91';
    var phoneText = widget.initialPhoneNumber.trim();

    for (final code in _countryCodes) {
      if (phoneText.startsWith('$code ')) {
        _selectedCountryCode = code;
        phoneText = phoneText.substring(code.length).trim();
        break;
      } else if (phoneText.startsWith(code)) {
        _selectedCountryCode = code;
        phoneText = phoneText.substring(code.length).trim();
        break;
      }
    }

    _phoneController = TextEditingController(text: phoneText);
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
    if (FrappeAuthRepository.devMobilePattern.hasMatch(digits)) return null; // dev login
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
    final fullPhone = '$_selectedCountryCode $digits';

    // essdee_attendance.api.send_otp -> SMS with a 4-digit OTP.
    setState(() => _sending = true);
    try {
      await ref.read(authRepositoryProvider).sendOtp(digits);
    } on ApiException catch (e) {
      setState(() => _phoneError = e.message);
      return;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (mounted) context.go('/otp-verification', extra: fullPhone);
  }

  @override
  Widget build(BuildContext context) {
    final hasError = _phoneError != null;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _clearValidationOnTouch(),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/essdee.png',
                        width: 64,
                        height: 64,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Login to Essdee HRMS',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter your registered mobile number to continue',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF8E8E93),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFF0F0F2),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.045),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Mobile Number',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Color.fromARGB(255, 26, 26, 26),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              height: 48,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: hasError
                                      ? const Color(0xFFD93025)
                                      : const Color(0xFFE5E5EA),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                children: [
                                  PopupMenuButton<String>(
                                    tooltip: '',
                                    initialValue: _selectedCountryCode,
                                    position: PopupMenuPosition.under,
                                    offset: const Offset(0, 6),
                                    color: Colors.white,
                                    elevation: 4,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: const BorderSide(
                                        color: Color(0xFFF0F0F2),
                                        width: 1,
                                      ),
                                    ),
                                    onSelected: (value) {
                                      setState(() {
                                        _selectedCountryCode = value;
                                      });
                                    },
                                    itemBuilder: (context) {
                                      return _countryCodes.map((code) {
                                        final isSelected =
                                            code == _selectedCountryCode;
                                        return PopupMenuItem<String>(
                                          value: code,
                                          height: 40,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                code,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: isSelected
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: isSelected
                                                      ? const Color(0xFF0A0A0A)
                                                      : const Color(0xFF3A3A3C),
                                                ),
                                              ),
                                              if (isSelected)
                                                const Icon(
                                                  Icons.check_rounded,
                                                  size: 16,
                                                  color: Color(0xFF0A0A0A),
                                                ),
                                            ],
                                          ),
                                        );
                                      }).toList();
                                    },
                                    child: Container(
                                      height: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFAFAFC),
                                        borderRadius: BorderRadius.horizontal(
                                          left: Radius.circular(9),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            _selectedCountryCode,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1A1A1A),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 18,
                                            color: Color(0xFF3A3A3C),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 26,
                                    color: const Color(0xFFE5E5EA),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _phoneController,
                                      keyboardType: TextInputType.phone,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: Color(0xFF1A1A1A),
                                      ),
                                      validator: _validatePhone,
                                      onChanged: (value) {
                                        if (_phoneError != null) {
                                          setState(() {
                                            _phoneError = _validatePhone(value);
                                          });
                                        }
                                      },
                                      decoration: const InputDecoration(
                                        hintText: '98765 43210',
                                        hintStyle: TextStyle(
                                          fontSize: 15,
                                          color: Color(0xFFAEAEB2),
                                        ),
                                        border: InputBorder.none,
                                        errorStyle: TextStyle(
                                          height: 0,
                                          fontSize: 0,
                                        ),
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                              ),
                            ),
                            if (hasError) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    size: 14,
                                    color: Color(0xFFD93025),
                                  ),
                                  const SizedBox(width: 4),
                                  // Flexible lets long errors wrap instead
                                  // of overflowing on narrow screens.
                                  Flexible(
                                    child: Text(
                                      _phoneError!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFD93025),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 46,
                              child: ElevatedButton(
                                onPressed: _sending ? null : _onSendOtp,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.accent,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Send OTP',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Center(
                              child: Text(
                                'An OTP will be sent via SMS for verification',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFAEAEB2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
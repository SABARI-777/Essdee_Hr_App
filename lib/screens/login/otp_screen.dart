import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../data/api/api_client.dart';
import '../../providers/hr_actions.dart';
import '../../providers/hr_providers.dart';

class EssdeeOtpScreen extends ConsumerStatefulWidget {
  final String phoneNumber;

  const EssdeeOtpScreen({
    super.key,
    this.phoneNumber = '',
  });

  @override
  ConsumerState<EssdeeOtpScreen> createState() => _EssdeeOtpScreenState();
}

class _EssdeeOtpScreenState extends ConsumerState<EssdeeOtpScreen> {
  bool _verifying = false; // true while waiting for the server

  /// "+91 9876543210" -> "9876543210" (the backend adds 91 itself).
  String get _mobileNo => widget.phoneNumber.split(' ').last;
  static const int _otpLength = 4;
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  String? _otpError;

  /// A code was just sent: wait this long before another one can be asked for.
  static const resendCooldown = Duration(seconds: 30);
  int _resendSeconds = 0;
  Timer? _resendTimer;
  bool _resending = false;

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = resendCooldown.inSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _resendSeconds--);
      if (_resendSeconds <= 0) timer.cancel();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startResendCooldown());
    _controllers = List.generate(_otpLength, (_) => TextEditingController());
    _focusNodes = List.generate(
      _otpLength,
      (index) => FocusNode(
        onKeyEvent: (node, event) => _onKeyEvent(event, index),
      ),
    );
  }

  // Backspace in an EMPTY box: onChanged is not called (text didn't change),
  // so we listen to the key itself, clear the previous box and move back.
  KeyEventResult _onKeyEvent(KeyEvent event, int index) {
    final isBackspace = (event is KeyDownEvent || event is KeyRepeatEvent) &&
        event.logicalKey == LogicalKeyboardKey.backspace;

    if (isBackspace && _controllers[index].text.isEmpty && index > 0) {
      _controllers[index - 1].clear();
      _focusNodes[index - 1].requestFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _controllers.map((c) => c.text).join();

  String? _validateOtp() {
    final code = _otpCode.trim();
    if (code.isEmpty) {
      return 'Please enter the OTP';
    }
    if (code.length < _otpLength) {
      return 'Please enter all $_otpLength digits of the OTP';
    }
    return null;
  }

  void _clearValidationOnTouch() {
    if (_otpError != null) {
      setState(() {
        _otpError = null;
      });
    }
  }

  void _onChanged(String value, int index) {
    final digits = value.replaceAll(RegExp(r'\D'), '');

    if (digits.length >= _otpLength) {
      // Case 1: full OTP pasted -> fill every box starting from the first.
      for (int i = 0; i < _otpLength; i++) {
        _controllers[i].text = digits[i];
      }
      _focusNodes[_otpLength - 1].requestFocus();
    } else if (value.length > 1) {
      // Case 2: user typed into a box that already had a digit.
      // Keep only the newly typed digit (the one just before the cursor)
      // in THIS box, instead of overwriting the boxes from index 0.
      final cursor = _controllers[index].selection.baseOffset;
      final newChar = (cursor > 0 && cursor <= value.length)
          ? value[cursor - 1]
          : value[value.length - 1];
      _controllers[index].text = newChar;
      if (index < _otpLength - 1) {
        _focusNodes[index + 1].requestFocus();
      }
    } else if (value.isNotEmpty && index < _otpLength - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    if (_otpError != null) {
      setState(() {
        _otpError = _validateOtp();
      });
    }
  }

  Future<void> _onResendCode() async {
    if (_resendSeconds > 0 || _resending) return;
    setState(() => _resending = true);
    try {
      await ref.read(authRepositoryProvider).sendOtp(_mobileNo);
    } on ApiException catch (e) {
      setState(() => _otpError = e.message);
      return;
    } finally {
      if (mounted) setState(() => _resending = false);
    }
    if (!mounted) return;
    _startResendCooldown();
    for (final controller in _controllers) {
      controller.clear();
    }
    setState(() {
      _otpError = null;
    });
    _focusNodes.first.requestFocus();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('OTP code resent')),
    );
  }

  Future<void> _onLogin() async {
    final error = _validateOtp();
    setState(() {
      _otpError = error;
    });

    if (error != null) {
      return;
    }

    // essdee_attendance.api.verify_otp -> server returns OAuth tokens.
    setState(() => _verifying = true);
    try {
      await ref.read(authRepositoryProvider).verifyOtp(_mobileNo, _otpCode);
    } on ApiException catch (e) {
      setState(() => _otpError = e.message);
      return;
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
    if (!mounted) return;
    HrActions(ref).clearUserData();
    // context.go (not push) replaces login/OTP, so Back won't return here.
    context.go('/home');
  }

 void _onEditMobileNumber() {
  context.go('/login', extra: widget.phoneNumber);
}

  @override
  Widget build(BuildContext context) {
    final hasError = _otpError != null;
    final displayPhone =
        widget.phoneNumber.isEmpty ? 'your mobile number' : widget.phoneNumber;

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
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          'Enter the OTP sent to $displayPhone',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF8E8E93),
                          ),
                        ),
                        InkWell(
                          onTap: _onEditMobileNumber,
                          borderRadius: BorderRadius.circular(6),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(
                              Icons.edit_outlined,
                              size: 15,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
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
                            'Enter OTP',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF3A3A3C),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(_otpLength, (index) {
                              return Padding(
                                padding: EdgeInsets.only(
                                  right: index == _otpLength - 1 ? 0 : 12,
                                ),
                                child: SizedBox(
                                  width: 52,
                                  height: 46,
                                  child: TextField(
                                    controller: _controllers[index],
                                    focusNode: _focusNodes[index],
                                    keyboardType: TextInputType.number,
                                    textAlign: TextAlign.center,
                                    maxLength: _otpLength,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1A1A1A),
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: hasError
                                              ? const Color(0xFFD93025)
                                              : const Color(0xFFE5E5EA),
                                          width: hasError ? 1.2 : 0.6,
                                        ),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: hasError
                                              ? const Color(0xFFD93025)
                                              : AppColors.accent,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                    onChanged: (value) =>
                                        _onChanged(value, index),
                                  ),
                                ),
                              );
                            }),
                          ),
                          if (hasError) ...[
                            const SizedBox(height: 8),
                            Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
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
                                      _otpError!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFD93025),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Center(
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                const Text(
                                  "Didn't get a code? ",
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF8E8E93),
                                  ),
                                ),
                                if (_resendSeconds > 0)
                                  Text(
                                    'Resend in 0:${_resendSeconds.toString().padLeft(2, '0')}',
                                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF8E8E93)),
                                  )
                                else
                                  GestureDetector(
                                    onTap: _resending ? null : _onResendCode,
                                    child: const Text(
                                      'Resend the code',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.mid,
                                        decoration: TextDecoration.underline,
                                        decorationColor: AppColors.mid,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 46,
                            child: ElevatedButton(
                              onPressed: _verifying ? null : _onLogin,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Login',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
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
    );
  }
}
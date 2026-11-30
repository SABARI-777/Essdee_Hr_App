import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/core/service_providers.dart';
import '../../providers/core/session_actions.dart';
import '../../services/services.dart';
import 'widgets/auth_layout.dart';
import 'widgets/otp_components.dart';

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
      await ref.read(authServiceProvider).sendOtp(_mobileNo);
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
      await ref.read(authServiceProvider).verifyOtp(_mobileNo, _otpCode);
    } on ApiException catch (e) {
      setState(() => _otpError = e.message);
      return;
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
    if (!mounted) return;
    SessionActions(ref).clearUserData();
    // context.go (not push) replaces login/OTP, so Back won't return here.
    context.go('/home');
  }

  void _onEditMobileNumber() {
    context.go('/login', extra: widget.phoneNumber);
  }

  @override
  Widget build(BuildContext context) {
    final displayPhone =
        widget.phoneNumber.isEmpty ? 'your mobile number' : widget.phoneNumber;

    return AuthPageScaffold(
      onTapDown: _clearValidationOnTouch,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AuthHeader(
            subtitle: OtpSubtitle(
              displayPhone: displayPhone,
              onEditMobileNumber: _onEditMobileNumber,
            ),
          ),
          const SizedBox(height: 32),
          AuthCard(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
            children: [
              OtpCodeInput(
                controllers: _controllers,
                focusNodes: _focusNodes,
                hasError: _otpError != null,
                onChanged: _onChanged,
              ),
              if (_otpError != null) ...[
                const SizedBox(height: 8),
                AuthFieldError(message: _otpError!, isCentered: true),
              ],
              const SizedBox(height: 16),
              ResendCodeRow(
                secondsLeft: _resendSeconds,
                isResending: _resending,
                onResend: _onResendCode,
              ),
              const SizedBox(height: 16),
              AuthActionButton(label: 'Login', onPressed: _verifying ? null : _onLogin),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import 'auth_layout.dart';

/// "Enter the OTP sent to ..." with an edit icon to go back and change the number.
class OtpSubtitle extends StatelessWidget {
  final String displayPhone;
  final VoidCallback onEditMobileNumber;

  const OtpSubtitle({super.key, required this.displayPhone, required this.onEditMobileNumber});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        AuthSubtitleText('Enter the OTP sent to $displayPhone'),
        InkWell(
          onTap: onEditMobileNumber,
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
    );
  }
}

/// "Enter OTP" label and one box per digit.
class OtpCodeInput extends StatelessWidget {
  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final bool hasError;
  final void Function(String value, int index) onChanged;

  const OtpCodeInput({
    super.key,
    required this.controllers,
    required this.focusNodes,
    required this.hasError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final length = controllers.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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
          children: List.generate(length, (index) {
            return Padding(
              padding: EdgeInsets.only(right: index == length - 1 ? 0 : 12),
              child: OtpDigitBox(
                controller: controllers[index],
                focusNode: focusNodes[index],
                maxLength: length,
                hasError: hasError,
                onChanged: (value) => onChanged(value, index),
              ),
            );
          }),
        ),
      ],
    );
  }
}

/// A single OTP digit box. [maxLength] allows a full code to be pasted in.
class OtpDigitBox extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final int maxLength;
  final bool hasError;
  final ValueChanged<String> onChanged;

  const OtpDigitBox({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.maxLength,
    required this.hasError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 46,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: maxLength,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1A1A1A),
        ),
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: hasError ? authErrorColor : const Color(0xFFE5E5EA),
              width: hasError ? 1.2 : 0.6,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: hasError ? authErrorColor : AppColors.accent,
              width: 1.5,
            ),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

/// "Didn't get a code?" with a countdown, then a resend link.
class ResendCodeRow extends StatelessWidget {
  final int secondsLeft;
  final bool isResending;
  final VoidCallback onResend;

  const ResendCodeRow({
    super.key,
    required this.secondsLeft,
    required this.isResending,
    required this.onResend,
  });

  @override
  Widget build(BuildContext context) {
    const hintStyle = TextStyle(fontSize: 12.5, color: Color(0xFF8E8E93));
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        children: [
          const Text("Didn't get a code? ", style: hintStyle),
          if (secondsLeft > 0)
            Text(
              'Resend in 0:${secondsLeft.toString().padLeft(2, '0')}',
              style: hintStyle,
            )
          else
            GestureDetector(
              onTap: isResending ? null : onResend,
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
    );
  }
}

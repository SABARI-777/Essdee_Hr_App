import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import 'auth_layout.dart';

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
              color: AuthColors.text,
            ),
          ),
        ),
      ],
    );
  }
}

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
            color: AuthColors.label,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          // Flexible: on very narrow phones the boxes shrink a little instead of overflowing.
          children: List.generate(length, (index) {
            return Flexible(
              child: Padding(
                padding: EdgeInsets.only(right: index == length - 1 ? 0 : 12),
                child: OtpDigitBox(
                  controller: controllers[index],
                  focusNode: focusNodes[index],
                  maxLength: length,
                  hasError: hasError,
                  onChanged: (value) => onChanged(value, index),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}

/// [maxLength] allows a full code to be pasted in.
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
    // At least 46 tall; taller with large text instead of cutting the digit off.
    return ConstrainedBox(
      constraints: const BoxConstraints.tightFor(width: 52).copyWith(minHeight: 46),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: maxLength,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AuthColors.text,
        ),
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: hasError ? authErrorColor : AuthColors.border,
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
    const hintStyle = TextStyle(fontSize: 12.5, color: AuthColors.hint);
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

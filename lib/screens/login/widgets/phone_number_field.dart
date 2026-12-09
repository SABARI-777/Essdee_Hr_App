import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';

import 'auth_layout.dart';

class PhoneNumberField extends StatelessWidget {
  final String countryCode;
  final TextEditingController controller;
  final bool hasError;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onChanged;

  const PhoneNumberField({
    super.key,
    required this.countryCode,
    required this.controller,
    required this.hasError,
    required this.validator,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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
          // At least 48 tall; taller with large text instead of cutting the number off.
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasError ? authErrorColor : AuthColors.border,
              width: 1.2,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CountryCodePrefix(countryCode: countryCode),
              Center(
                child: Container(
                  width: 1,
                  height: 26,
                  color: AuthColors.border,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: Center(child: _buildInput())),
              const SizedBox(width: 12),
            ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInput() {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      style: const TextStyle(
        fontSize: 15,
        color: AuthColors.text,
      ),
      validator: validator,
      onChanged: onChanged,
      decoration: const InputDecoration(
        hintText: '98765 43210',
        hintStyle: TextStyle(
          fontSize: 15,
          color: AuthColors.placeholder,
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
    );
  }
}

class CountryCodePrefix extends StatelessWidget {
  final String countryCode;

  const CountryCodePrefix({super.key, required this.countryCode});

  @override
  Widget build(BuildContext context) {
    // The server matches Employee.cell_number as an Indian number.
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: AuthColors.fieldFill,
        borderRadius: BorderRadius.horizontal(left: Radius.circular(9)),
      ),
      child: Text(
        countryCode,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: AuthColors.text,
        ),
      ),
    );
  }
}

class SmsNotice extends StatelessWidget {
  const SmsNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'An OTP will be sent via SMS for verification',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          color: AuthColors.placeholder,
        ),
      ),
    );
  }
}

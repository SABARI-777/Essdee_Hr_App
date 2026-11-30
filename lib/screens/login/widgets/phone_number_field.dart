import 'package:material_ui/material_ui.dart';

import 'auth_layout.dart';

/// "Mobile Number" label with a fixed country-code prefix and the number input.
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
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasError ? authErrorColor : const Color(0xFFE5E5EA),
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              CountryCodePrefix(countryCode: countryCode),
              Container(
                width: 1,
                height: 26,
                color: const Color(0xFFE5E5EA),
              ),
              const SizedBox(width: 12),
              Expanded(child: _buildInput()),
              const SizedBox(width: 12),
            ],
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
        color: Color(0xFF1A1A1A),
      ),
      validator: validator,
      onChanged: onChanged,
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
    );
  }
}

/// Grey country-code box on the left of the phone input.
class CountryCodePrefix extends StatelessWidget {
  final String countryCode;

  const CountryCodePrefix({super.key, required this.countryCode});

  @override
  Widget build(BuildContext context) {
    // The server matches Employee.cell_number as an Indian number.
    return Container(
      height: double.infinity,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFFFAFAFC),
        borderRadius: BorderRadius.horizontal(left: Radius.circular(9)),
      ),
      child: Text(
        countryCode,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1A1A1A),
        ),
      ),
    );
  }
}

/// Small note under the Send OTP button.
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
          color: Color(0xFFAEAEB2),
        ),
      ),
    );
  }
}

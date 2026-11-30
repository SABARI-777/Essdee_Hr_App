import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';

const authErrorColor = Color(0xFFD93025);

/// White, centered, scrollable page shared by the login and OTP screens.
class AuthPageScaffold extends StatelessWidget {
  final VoidCallback onTapDown;
  final Widget child;

  const AuthPageScaffold({super.key, required this.onTapDown, required this.child});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => onTapDown(),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo, "Login to Essdee HRMS" title and a screen-specific subtitle.
class AuthHeader extends StatelessWidget {
  final Widget subtitle;

  const AuthHeader({super.key, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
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
        subtitle,
      ],
    );
  }
}

/// Grey subtitle text under the header title.
class AuthSubtitleText extends StatelessWidget {
  final String text;

  const AuthSubtitleText(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 13.5,
        color: Color(0xFF8E8E93),
      ),
    );
  }
}

/// Rounded white card with a soft shadow that holds the form.
class AuthCard extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  final List<Widget> children;

  const AuthCard({super.key, required this.padding, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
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
        children: children,
      ),
    );
  }
}

/// Red icon + message shown under an invalid field.
class AuthFieldError extends StatelessWidget {
  final String message;
  final bool isCentered;

  const AuthFieldError({super.key, required this.message, this.isCentered = false});

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: isCentered ? MainAxisSize.min : MainAxisSize.max,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 14,
          color: authErrorColor,
        ),
        const SizedBox(width: 4),
        // Flexible lets long errors wrap instead of overflowing.
        Flexible(
          child: Text(
            message,
            style: const TextStyle(
              fontSize: 12,
              color: authErrorColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
    return isCentered ? Center(child: row) : row;
  }
}

/// Full-width accent button; disabled while [onPressed] is null.
class AuthActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const AuthActionButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

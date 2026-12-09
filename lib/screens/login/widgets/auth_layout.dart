import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';

const authErrorColor = AuthColors.error;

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
          cacheWidth: (64 * MediaQuery.devicePixelRatioOf(context)).ceil(),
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
        color: AuthColors.hint,
      ),
    );
  }
}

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
          color: AuthColors.divider,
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

class AuthActionButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy; // a spinner, so a slow server doesn't look like a dead button

  const AuthActionButton({super.key, required this.label, required this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    // At least 46 tall; taller with large text.
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: double.infinity, minHeight: 46),
      child: ElevatedButton(
        onPressed: busy ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          disabledBackgroundColor: busy ? AppColors.accent : null,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: busy
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Text(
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

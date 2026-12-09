import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Shown instead of a frozen splash when the app could not start.
class StartupErrorScreen extends StatelessWidget {
  final VoidCallback onRetry;

  const StartupErrorScreen({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/images/company_logo_mark.png', height: 96, cacheHeight: (96 * MediaQuery.devicePixelRatioOf(context)).ceil()),
                  const SizedBox(height: 24),
                  const Text(
                    "Essdee HR couldn't start",
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Please try again. If this keeps happening, restart the phone or reinstall the app.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.accent),
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

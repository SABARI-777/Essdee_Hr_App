import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';

/// Same logo size and position as the native splash, so the switch is seamless.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            Center(child: Image.asset('assets/images/company_logo_mark.png', height: 128, cacheHeight: (128 * MediaQuery.devicePixelRatioOf(context)).ceil())),
            const Align(
              alignment: Alignment(0, 0.55),
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

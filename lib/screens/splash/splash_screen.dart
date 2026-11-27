import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Company logo with a loading indicator, shown while the app starts
/// (reading saved login, connecting to the server). Same logo size and
/// position as the native splash, so the switch is seamless.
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
            Center(child: Image.asset('assets/images/company_logo_mark.png', height: 128)),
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

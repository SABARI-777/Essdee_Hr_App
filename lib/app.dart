import 'package:material_ui/material_ui.dart';
import 'core/routes/app_router.dart';
import 'core/theme/app_colors.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ESSDEE HR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.accent,
        ),
        useMaterial3: true,
      ),
      routerConfig: AppRouter.router,
    );
  }
}
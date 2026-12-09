import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'router/app_router.dart';
import 'constants/app_colors.dart';
import 'providers/core/service_providers.dart';

class MyApp extends ConsumerWidget {
  /// Corner ribbon so a staging build is never mistaken for production.
  final bool showStagingBanner;

  const MyApp({super.key, this.showStagingBanner = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOffline = ref.watch(isOfflineProvider);
    return MaterialApp.router(
      title: 'ESSDEE HR',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      routerConfig: AppRouter.router,
      builder: (context, child) {
        // The Router keeps the same tree position online and offline, so
        // showing the banner never rebuilds the navigator or loses form input.
        final screen = ValueListenableBuilder<bool>(
          valueListenable: isOffline,
          child: child,
          builder: (context, offline, router) => Column(
            children: [
              if (offline) const _OfflineBanner(),
              Expanded(
                // The banner already covers the status bar area.
                child: MediaQuery.removePadding(context: context, removeTop: offline, child: router!),
              ),
            ],
          ),
        );
        // Dark status bar icons on the light screens, also when the phone is in dark mode;
        // app bars and the update screen set their own.
        final styled = AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.dark,
          child: PhoneWidth(child: screen),
        );
        if (!showStagingBanner) return styled;
        return Banner(
          message: 'STAGING',
          location: BannerLocation.topEnd,
          color: AppColors.warn,
          child: styled,
        );
      },
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return const Material(
      color: AppColors.accent,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.wifi_off_rounded, size: 16, color: Colors.white),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No connection. Pull down to refresh when you are back online.',
                  style: TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final appTheme = ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: AppColors.accent),
  useMaterial3: true,
  // White dialogs instead of the seed's light purple surface.
  dialogTheme: const DialogThemeData(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
  ),
);

/// Keeps the phone layout on tablets, desktops and the web: at most [maxWidth] wide, centred.
class PhoneWidth extends StatelessWidget {
  static const maxWidth = 600.0;
  final Widget child;

  const PhoneWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (media.size.width <= maxWidth) return child;
    return ColoredBox(
      color: AppColors.line,
      child: Center(
        child: SizedBox(
          width: maxWidth,
          // Screens that read the width see the column, not the window.
          child: MediaQuery(data: media.copyWith(size: Size(maxWidth, media.size.height)), child: child),
        ),
      ),
    );
  }
}

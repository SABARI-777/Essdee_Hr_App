import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../constants/app_colors.dart';
import '../../providers/core/service_providers.dart';
import '../../router/app_router.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';

final _releaseProvider = FutureProvider.autoDispose<AppRelease?>((ref) async {
  final updater = ref.watch(appUpdaterProvider);
  return updater?.takeStartupRelease() ?? await updater?.fetchStatus();
});

/// Shown when this version is older than the server allows; it cannot be closed.
class UpdateScreen extends ConsumerStatefulWidget {
  const UpdateScreen({super.key});

  @override
  ConsumerState<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends ConsumerState<UpdateScreen> {
  bool _updating = false;

  Future<void> _update(AppRelease release) async {
    final updater = ref.read(appUpdaterProvider);
    if (updater == null) return;
    setState(() => _updating = true);
    try {
      await updater.update(release);
    } catch (e) {
      if (mounted) showMessage(context, readableError(e, "Couldn't start the update. Please try again."));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  /// HR lowered the required version (or this app was updated): carry on.
  Future<void> _leave() async {
    AppRouter.updateRequired.value = false;
    final loggedIn = await ref.read(authServiceProvider).isLoggedIn;
    if (!mounted) return;
    // Pushes were held back while the update was required.
    if (loggedIn) unawaited(ref.read(pushServiceProvider).start());
    context.go(loggedIn ? '/home' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_releaseProvider, (_, next) {
      if (next.value?.updateRequired == false) _leave();
    });
    final release = ref.watch(_releaseProvider);
    final device = ref.watch(appUpdaterProvider)?.device;
    final details = release.value;
    final message = details?.message?.trim() ?? '';
    // White status bar icons on the purple backdrop.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        child: Scaffold(
          body: Stack(
            children: [
              const Positioned.fill(child: _Backdrop()),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: _GlassCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _GlassIcon(),
                          const SizedBox(height: 20),
                          const Text(
                            'Update required',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            message.isNotEmpty
                                ? message
                                : 'A new version of Essdee HR is available. Please update to keep using the app.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14, height: 1.45, color: Colors.white.withValues(alpha: 0.82)),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (device != null) _GlassChip('Your version: ${device.appVersion}'),
                              if (details?.appVersion != null)
                                _GlassChip('New version: ${details!.appVersion}', highlighted: true),
                            ],
                          ),
                          const SizedBox(height: 26),
                          if (device == null)
                            // Browser or desktop: no store to open.
                            kIsWeb
                                ? _GlassButton(
                                    label: 'Reload page',
                                    onPressed: () => launchUrl(Uri.base, webOnlyWindowName: '_self'),
                                  )
                                : const Text(
                                    'Please install the latest version of Essdee HR.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Colors.white),
                                  )
                          else if (release.hasError) ...[
                            Text(
                              readableError(release.error!, "Couldn't check for the update."),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 13, color: Colors.white),
                            ),
                            const SizedBox(height: 12),
                            _GlassButton(
                              label: 'Try again',
                              outlined: true,
                              onPressed: () => ref.invalidate(_releaseProvider),
                            ),
                          ]
                          else
                            _GlassButton(
                              label: 'Update',
                              busy: _updating || release.isLoading,
                              onPressed: details == null ? null : () => _update(details),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Company purple gradient with two soft glows for the glass to blur.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.accent, Color(0xFF5E1A47), AppColors.mid],
          ),
        ),
        child: Stack(
          children: [
            Positioned(top: -60, right: -40, child: _Glow(size: 220, color: Color(0xFFE59BCB))),
            Positioned(bottom: -80, left: -60, child: _Glow(size: 260, color: Color(0xFFB4639A))),
          ],
        ),
      );
}

class _Glow extends StatelessWidget {
  final double size;
  final Color color;

  const _Glow({required this.size, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)]),
        ),
      );
}

/// Frosted glass: blurs what is behind it, with a light edge.
class _GlassCard extends StatelessWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white.withValues(alpha: 0.20), Colors.white.withValues(alpha: 0.07)],
                ),
              ),
              child: child,
            ),
          ),
        ),
      );
}

class _GlassIcon extends StatelessWidget {
  const _GlassIcon();

  @override
  Widget build(BuildContext context) => Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: const Icon(Icons.system_update_rounded, size: 42, color: Colors.white),
      );
}

class _GlassChip extends StatelessWidget {
  final String text;
  final bool highlighted;

  const _GlassChip(this.text, {this.highlighted = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: highlighted ? 0.24 : 0.10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: Colors.white,
            fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      );
}

/// White pill on the glass; outlined for the secondary "Try again".
class _GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outlined;

  const _GlassButton({required this.label, required this.onPressed, this.busy = false, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    const size = Size.fromHeight(50);
    if (outlined) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: size,
          shape: shape,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.6)),
        ),
        child: Text(label),
      );
    }
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.accent,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.55),
        minimumSize: size,
        shape: shape,
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      child: busy
          // Its own layer: the spinning doesn't repaint the blurred card behind it.
          ? const RepaintBoundary(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accent),
              ),
            )
          : Text(label),
    );
  }
}

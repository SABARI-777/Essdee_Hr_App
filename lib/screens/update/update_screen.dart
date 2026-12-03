import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../providers/core/service_providers.dart';
import '../../services/services.dart';
import '../../widgets/widgets.dart';

final _releaseProvider = FutureProvider.autoDispose<AppRelease?>(
  (ref) => ref.watch(appUpdaterProvider)?.fetchStatus(),
);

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

  @override
  Widget build(BuildContext context) {
    final release = ref.watch(_releaseProvider);
    final device = ref.watch(appUpdaterProvider)?.device;
    final details = release.value;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.system_update_rounded, size: 72, color: AppColors.accent),
                const SizedBox(height: 20),
                const Text(
                  'Update required',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.accent),
                ),
                const SizedBox(height: 10),
                Text(
                  details?.message?.trim().isNotEmpty == true
                      ? details!.message!
                      : 'A new version of Essdee HR is available. Please update to keep using the app.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppColors.mid),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    if (device != null) 'Your version: ${device.appVersion}',
                    if (details?.appVersion != null) 'New version: ${details!.appVersion}',
                  ].join('   ·   '),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 28),
                if (release.hasError)
                  SecondaryButton(
                    label: 'Try again',
                    icon: Icons.refresh_rounded,
                    onPressed: () => ref.invalidate(_releaseProvider),
                  )
                else
                  PrimaryButton(
                    label: 'Update',
                    busy: _updating || release.isLoading,
                    onPressed: details == null ? null : () => _update(details),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

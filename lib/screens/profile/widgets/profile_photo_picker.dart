import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../providers/device_providers.dart';
import '../../../providers/hr_actions.dart';
import '../../../widgets/common.dart';

/// What the user chose in the bottom sheet.
enum _PhotoAction { camera, gallery, remove }

/// Bottom sheet: Take photo / Choose from gallery / Remove photo,
/// then saves the result as the profile photo.
Future<void> changeProfilePhoto(
  BuildContext context,
  WidgetRef ref, {
  required bool hasPhoto,
}) async {
  final picker = ref.read(imagePickerProvider);
  // Desktop (Linux/Windows/macOS) has no camera support in image_picker.
  final canUseCamera = picker.supportsImageSource(ImageSource.camera);

  final action = await showModalBottomSheet<_PhotoAction>(
    context: context,
    backgroundColor: Colors.white,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canUseCamera)
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(sheetContext, _PhotoAction.camera),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(sheetContext, _PhotoAction.gallery),
          ),
          if (hasPhoto)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Remove photo'),
              onTap: () => Navigator.pop(sheetContext, _PhotoAction.remove),
            ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return; // sheet dismissed

  final actions = HrActions(ref);
  try {
    if (action == _PhotoAction.remove) {
      await actions.updateProfilePhoto(null);
      if (context.mounted) showMessage(context, 'Profile photo removed.');
      return;
    }

    final file = await picker.pickImage(
      source: action == _PhotoAction.camera ? ImageSource.camera : ImageSource.gallery,
      // Shrink big camera photos: an avatar doesn't need 12 megapixels.
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
      preferredCameraDevice: CameraDevice.front,
    );
    if (file == null) return; // user cancelled the picker

    final bytes = await file.readAsBytes();
    await actions.updateProfilePhoto(bytes);
    if (context.mounted) showMessage(context, 'Profile photo updated.');
  } on PlatformException catch (e) {
    // e.g. camera/photos permission denied in phone settings
    if (context.mounted) {
      showMessage(
        context,
        e.code.contains('access_denied')
            ? 'Permission denied. Allow camera/photos access in Settings.'
            : "Couldn't open the ${action == _PhotoAction.camera ? 'camera' : 'gallery'}.",
      );
    }
  } catch (_) {
    if (context.mounted) showMessage(context, "Couldn't update the photo. Try again.");
  }
}

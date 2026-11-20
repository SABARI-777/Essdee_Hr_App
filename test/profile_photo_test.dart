import 'dart:convert';

import 'package:essdee_hr/app.dart';
import 'package:essdee_hr/core/routes/app_router.dart';
import 'package:essdee_hr/data/hr_repository.dart';
import 'package:essdee_hr/providers/device_providers.dart';
import 'package:essdee_hr/providers/hr_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

/// A real 1x1 PNG, so MemoryImage can decode it.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// Fake picker: no real gallery/camera, returns what the test wants.
class FakeImagePicker extends ImagePicker {
  final bool cameraSupported;
  final Object? error; // throw this instead of returning a photo
  final bool cancel; // user closes the picker without choosing
  ImageSource? lastSource;

  FakeImagePicker({this.cameraSupported = true, this.error, this.cancel = false});

  @override
  bool supportsImageSource(ImageSource source) =>
      source == ImageSource.gallery || cameraSupported;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    if (error != null) throw error!;
    if (cancel) return null;
    return XFile.fromData(tinyPng, name: 'me.png', mimeType: 'image/png');
  }
}

Future<void> openProfile(WidgetTester tester, FakeImagePicker picker) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        hrRepositoryProvider.overrideWithValue(HrRepository()),
        imagePickerProvider.overrideWithValue(picker),
      ],
      child: const MyApp(),
    ),
  );
  AppRouter.router.go('/home');
  await tester.pumpAndSettle();
  AppRouter.router.push('/profile');
  await tester.pumpAndSettle();
}

/// Does the avatar inside [scope] show a photo?
bool avatarHasPhoto(WidgetTester tester, Finder scope) {
  final avatar = tester.widget<CircleAvatar>(
    find.descendant(of: scope, matching: find.byType(CircleAvatar)).first,
  );
  return avatar.foregroundImage != null;
}

/// Changes go through the repository (fake 400 ms delay): wait for it.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpAndSettle();
}

void main() {
  final profileAvatar = find.byTooltip('Change profile photo');

  testWidgets('choose from gallery sets the photo on profile and top bar',
      (tester) async {
    final picker = FakeImagePicker();
    await openProfile(tester, picker);
    expect(avatarHasPhoto(tester, profileAvatar), isFalse); // initial letter

    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await settle(tester);

    expect(picker.lastSource, ImageSource.gallery);
    expect(find.text('Profile photo updated.'), findsOneWidget);
    expect(avatarHasPhoto(tester, profileAvatar), isTrue);

    // Top bar avatar uses the same employee data.
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(avatarHasPhoto(tester, find.byTooltip('Profile')), isTrue);
  });

  testWidgets('take photo uses the camera; remove photo clears it', (tester) async {
    final picker = FakeImagePicker();
    await openProfile(tester, picker);

    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    expect(find.text('Remove photo'), findsNothing); // nothing to remove yet
    await tester.tap(find.text('Take photo'));
    await settle(tester);
    expect(picker.lastSource, ImageSource.camera);

    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove photo'));
    await settle(tester);

    expect(find.text('Profile photo removed.'), findsOneWidget);
    expect(avatarHasPhoto(tester, profileAvatar), isFalse);
  });

  testWidgets('no camera option when the device has no camera (desktop)',
      (tester) async {
    await openProfile(tester, FakeImagePicker(cameraSupported: false));
    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    expect(find.text('Take photo'), findsNothing);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  testWidgets('cancelling the picker changes nothing', (tester) async {
    await openProfile(tester, FakeImagePicker(cancel: true));
    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await settle(tester);

    expect(find.byType(SnackBar), findsNothing);
    expect(avatarHasPhoto(tester, profileAvatar), isFalse);
  });

  testWidgets('permission denied shows a helpful message', (tester) async {
    await openProfile(
      tester,
      FakeImagePicker(error: PlatformException(code: 'photo_access_denied')),
    );
    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose from gallery'));
    await settle(tester);

    expect(
      find.text('Permission denied. Allow camera/photos access in Settings.'),
      findsOneWidget,
    );
  });
}

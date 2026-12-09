import 'package:essdee_hr/services/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const androidIdChannel = MethodChannel('android_id');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Essdee HR', packageName: 'com.essdeegroups.hr.staging', version: '1.4.0',
      buildNumber: '7', buildSignature: '',
    );
    FlutterSecureStorage.setMockInitialValues({});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(androidIdChannel, null);
  });

  test('Android: the id is the system ANDROID_ID; version and package come from the build', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(androidIdChannel, (_) async => 'a1b2c3d4');

    final device = (await AppDevice.load())!;

    expect(device.deviceId, 'a1b2c3d4');
    expect(device.platform, 'Android');
    expect(device.appVersion, '1.4.0');
    expect(device.packageName, 'com.essdeegroups.hr.staging');
    expect(device.headers, {'X-Device-Id': 'a1b2c3d4', 'X-App-Version': '1.4.0'});
    expect(device.info['platform'], 'Android');
  });

  test('without an ANDROID_ID a random id is saved once and reused on the next launch', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(androidIdChannel, (_) async => null);

    final first = (await AppDevice.load())!.deviceId;
    final second = (await AppDevice.load())!.deviceId;

    expect(first, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(second, first);
  });

  test('iOS keeps its id in the Keychain', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    FlutterSecureStorage.setMockInitialValues({'device_id': 'kept-in-keychain'});

    final device = (await AppDevice.load())!;

    expect(device.deviceId, 'kept-in-keychain');
    expect(device.platform, 'iOS');
  });

  test('desktop has no device: only phones are checked', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(await AppDevice.load(), isNull);
  });
}

@TestOn('vm')
library;

import 'dart:io';

import 'package:essdee_hr/utils/open_file/open_file_io.dart';
import 'package:essdee_hr/utils/open_file/open_file_error.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_filex/open_filex.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late List<String> launched;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('essdee_open_file_');
    launched = [];
    // path_provider's temporary folder, pointed at a throwaway folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => call.method == 'getTemporaryDirectory' ? temp.path : null,
    );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
    temp.deleteSync(recursive: true);
  });

  FileLauncher answers(ResultType type, [String message = '']) => (path) async {
        launched.add(path);
        return OpenResult(type: type, message: message);
      };

  test('downloaded bytes are saved under attachments/ and handed to the viewer', () async {
    await openFile('leave letter.pdf', bytes: Uint8List.fromList([1, 2, 3]), launch: answers(ResultType.done));

    expect(launched.single, '${temp.path}/attachments/leave letter.pdf');
    expect(File(launched.single).readAsBytesSync(), [1, 2, 3]);
  });

  test('a file picked on this phone opens from where it is, without a copy', () async {
    await openFile('photo.jpg', path: '/storage/photo.jpg', launch: answers(ResultType.done));

    expect(launched.single, '/storage/photo.jpg');
    expect(Directory('${temp.path}/attachments').existsSync(), isFalse);
  });

  test('a server file name cannot write outside the attachments folder', () async {
    await openFile('../../secrets/x.pdf', bytes: Uint8List(1), launch: answers(ResultType.done));

    expect(launched.single, '${temp.path}/attachments/x.pdf');
  });

  test('each viewer failure becomes a message the person can act on', () async {
    final cases = {
      ResultType.noAppToOpen: 'No app on this phone can open a.docx. Install a viewer for this file type.',
      ResultType.permissionDenied: 'The phone did not allow opening a.docx.',
      ResultType.fileNotFound: "Couldn't open a.docx: gone",
      ResultType.error: "Couldn't open a.docx: gone",
    };
    for (final MapEntry(key: type, value: message) in cases.entries) {
      await expectLater(
        openFile('a.docx', bytes: Uint8List(1), launch: answers(type, 'gone')),
        throwsA(isA<OpenFileError>().having((e) => e.message, 'message', message)),
        reason: '$type',
      );
    }
  });

  test('no bytes and no path says the file is not available', () async {
    await expectLater(
      openFile('a.pdf', launch: answers(ResultType.done)),
      throwsA(isA<OpenFileError>().having((e) => e.message, 'message', "a.pdf isn't on this phone or the server.")),
    );
    expect(launched, isEmpty);
  });

  test('an install without the viewer plugin says to reinstall', () async {
    await expectLater(
      openFile('a.pdf', bytes: Uint8List(1), launch: (_) => throw MissingPluginException()),
      throwsA(isA<OpenFileError>().having((e) => e.message, 'message', contains('Reinstall'))),
    );
  });

  test('opened files are deleted at logout; nothing there is fine too', () async {
    await openFile('a.pdf', bytes: Uint8List(1), launch: answers(ResultType.done));
    expect(Directory('${temp.path}/attachments').existsSync(), isTrue);

    await deleteOpenedFiles();
    expect(Directory('${temp.path}/attachments').existsSync(), isFalse);
    await deleteOpenedFiles(); // already gone: no error
  });
}

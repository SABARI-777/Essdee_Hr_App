@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:essdee_hr/utils/open_file/open_file_error.dart';
import 'package:essdee_hr/utils/open_file/open_file_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// Records what the page asked the browser to do.
class _FakeBrowser extends BrowserFiles {
  final bool allowsTabs;
  final tabs = <String>[];
  final downloads = <(String, String)>[];
  final released = <String>[];

  _FakeBrowser({this.allowsTabs = true}) : super(keepFor: Duration.zero);

  @override
  bool openTab(String url) {
    tabs.add(url);
    return allowsTabs;
  }

  @override
  void download(String url, String name) => downloads.add((url, name));

  @override
  void release(String url) => released.add(url);
}

/// Reads a blob URL back, as the new tab would.
Future<(String, List<int>)> _read(String url) async {
  final response = await web.window.fetch(url.toJS).toDart;
  final blob = await response.blob().toDart;
  final buffer = await blob.arrayBuffer().toDart;
  return (blob.type, buffer.toDart.asUint8List().toList());
}

void main() {
  test('a PDF opens in a new tab with its bytes and type', () async {
    final browser = _FakeBrowser();
    await openFile('Leave.PDF', bytes: Uint8List.fromList([37, 80, 68, 70]), browser: browser);

    expect(browser.downloads, isEmpty);
    final (type, bytes) = await _read(browser.tabs.single);
    expect(type, 'application/pdf');
    expect(bytes, [37, 80, 68, 70]);
  });

  test('a blocked new tab falls back to a download', () async {
    final browser = _FakeBrowser(allowsTabs: false);
    await openFile('photo.jpg', bytes: Uint8List.fromList([1, 2]), browser: browser);

    expect(browser.tabs, hasLength(1));
    expect(browser.downloads.single.$2, 'photo.jpg');
    final (type, bytes) = await _read(browser.downloads.single.$1);
    expect(type, 'image/jpeg');
    expect(bytes, [1, 2]);
  });

  test('a file the browser cannot show is downloaded without trying a tab', () async {
    final browser = _FakeBrowser();
    await openFile('report.docx', bytes: Uint8List.fromList([9]), browser: browser);

    expect(browser.tabs, isEmpty);
    expect(browser.downloads.single.$2, 'report.docx');
    expect((await _read(browser.downloads.single.$1)).$1, 'application/octet-stream');
  });

  test('the blob is released afterwards, freeing its memory', () async {
    final browser = _FakeBrowser();
    await openFile('a.txt', bytes: Uint8List.fromList([65]), browser: browser);
    await Future<void>.delayed(Duration.zero);

    expect(browser.released, [browser.tabs.single]);
  });

  test('a file not uploaded yet asks to save the request first', () async {
    final browser = _FakeBrowser();
    await expectLater(
      openFile('new.pdf', path: null, browser: browser),
      throwsA(isA<OpenFileError>().having((e) => e.message, 'message', contains('Save the request first'))),
    );
    expect(browser.tabs, isEmpty);
  });

  test('the browser keeps no files, so logout has nothing to delete', () async {
    await deleteOpenedFiles();
    expect(safeFileName('a/b.pdf'), 'a/b.pdf'); // the browser names downloads itself
  });
}

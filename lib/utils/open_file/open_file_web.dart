import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'open_file_error.dart';

const _mimeTypes = {
  'pdf': 'application/pdf',
  'png': 'image/png',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'webp': 'image/webp',
  'heic': 'image/heic',
  'txt': 'text/plain',
};

/// What the browser does with a file's blob URL; tests pass a fake.
class BrowserFiles {
  /// How long the blob stays readable: the new tab or download has read it by then.
  final Duration keepFor;

  const BrowserFiles({this.keepFor = const Duration(minutes: 1)});

  /// False when the browser blocked the new tab.
  bool openTab(String url) => web.window.open(url, '_blank') != null;

  void download(String url, String name) => (web.HTMLAnchorElement()
        ..href = url
        ..download = name)
      .click();

  void release(String url) => web.URL.revokeObjectURL(url);
}

/// Opens the file in a new browser tab; downloads it if the tab is blocked or can't show it.
Future<void> openFile(String name, {Uint8List? bytes, String? path, BrowserFiles browser = const BrowserFiles()}) async {
  if (bytes == null) throw OpenFileError("$name isn't on the server yet. Save the request first.");
  final type = _mimeTypes[name.split('.').last.toLowerCase()];
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type ?? 'application/octet-stream'));
  final url = web.URL.createObjectURL(blob);
  final isOpened = type != null && browser.openTab(url);
  if (!isOpened) browser.download(url, name);
  Timer(browser.keepFor, () => browser.release(url));
}

/// Browsers keep no files of their own.
Future<void> deleteOpenedFiles() async {}

String safeFileName(String name) => name;

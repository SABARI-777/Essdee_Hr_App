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

/// Opens the file in a new browser tab; downloads it if the tab is blocked or can't show it.
Future<void> openFile(String name, {Uint8List? bytes, String? path}) async {
  if (bytes == null) throw OpenFileError("$name isn't on the server yet. Save the request first.");
  final type = _mimeTypes[name.split('.').last.toLowerCase()] ?? 'application/octet-stream';
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final tab = _mimeTypes.containsKey(name.split('.').last.toLowerCase()) ? web.window.open(url, '_blank') : null;
  if (tab == null) {
    (web.HTMLAnchorElement()
          ..href = url
          ..download = name)
        .click();
  }
  // The new tab or download has read the blob by then; free its memory.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}

/// Browsers keep no files of their own.
Future<void> deleteOpenedFiles() async {}

String safeFileName(String name) => name;

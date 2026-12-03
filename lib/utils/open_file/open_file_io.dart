import 'dart:io';

import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'open_file_error.dart';

/// Opens the file in the phone's viewer app; [bytes] are saved to a temp file first.
Future<void> openFile(String name, {Uint8List? bytes, String? path}) async {
  try {
    final result = await OpenFilex.open(path ?? await _saveToTemp(name, bytes));
    switch (result.type) {
      case ResultType.done:
        return;
      case ResultType.noAppToOpen:
        throw OpenFileError('No app on this phone can open $name. Install a viewer for this file type.');
      case ResultType.permissionDenied:
        throw OpenFileError('The phone did not allow opening $name.');
      case ResultType.fileNotFound:
      case ResultType.error:
        throw OpenFileError("Couldn't open $name: ${result.message}");
    }
  } on MissingPluginException {
    throw const OpenFileError('This install of the app cannot open files yet. Reinstall the app and try again.');
  }
}

Future<String> _saveToTemp(String name, Uint8List? bytes) async {
  if (bytes == null) throw OpenFileError("$name isn't on this phone or the server.");
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/attachments/$name');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

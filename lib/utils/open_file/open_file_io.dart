import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'open_file_error.dart';

/// Hands a file to the phone's viewer app; tests pass a fake.
typedef FileLauncher = Future<OpenResult> Function(String path);

/// Opens the file in the phone's viewer app; [bytes] are saved to a temp file first.
Future<void> openFile(String name, {Uint8List? bytes, String? path, FileLauncher launch = OpenFilex.open}) async {
  try {
    final result = await launch(path ?? await _saveToTemp(name, bytes));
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

Future<Directory> _openedFilesDirectory() async => Directory('${(await getTemporaryDirectory()).path}/attachments');

Future<String> _saveToTemp(String name, Uint8List? bytes) async {
  if (bytes == null) throw OpenFileError("$name isn't on this phone or the server.");
  final file = File('${(await _openedFilesDirectory()).path}/${safeFileName(name)}');
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

/// The last path part only, without characters Windows refuses, so a server
/// file name can never write outside the attachments folder.
String safeFileName(String name) {
  final base = name.split(RegExp(r'[\\/]')).last.replaceAll(RegExp(r'[<>:"|?*\x00-\x1F]'), '_').trim();
  return base.isEmpty || base == '.' || base == '..' ? 'attachment' : base;
}

/// HR documents opened on this phone; removed at logout and at startup.
Future<void> deleteOpenedFiles() async {
  try {
    final dir = await _openedFilesDirectory();
    if (await dir.exists()) await dir.delete(recursive: true);
  } catch (e) {
    debugPrint('Opened attachments not deleted: $e');
  }
}

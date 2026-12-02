import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Opens the file in the phone's viewer app; [bytes] are saved to a temp file first.
Future<void> openFile(String name, {Uint8List? bytes, String? path}) async {
  var target = path;
  if (target == null) {
    if (bytes == null) throw ArgumentError('Nothing to open for $name');
    final dir = await getTemporaryDirectory();
    target = '${dir.path}/$name';
    await File(target).writeAsBytes(bytes);
  }
  final result = await OpenFilex.open(target);
  if (result.type != ResultType.done) throw StateError(result.message);
}

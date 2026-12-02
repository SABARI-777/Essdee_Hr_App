import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/hr_request.dart';
import '../../utils/open_file/open_file.dart';

/// An interface because static FilePicker.pickFiles can't be faked in tests.
abstract class AttachmentPicker {
  Future<List<Attachment>> pick();
}

class FileAttachmentPicker implements AttachmentPicker {
  static const allowedExtensions = [
    'jpg', 'jpeg', 'png', 'heic', 'webp',
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt',
  ];

  @override
  Future<List<Attachment>> pick() async {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Attach images or documents',
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    return [
      for (final f in files)
        Attachment(
          name: f.name,
          sizeBytes: f.lengthSync() ?? await f.length() ?? 0,
          path: f.path,
          // Browsers give no file path, so keep the content for the upload.
          bytes: f.path == null ? await f.readAsBytes() : null,
        ),
    ];
  }
}

final attachmentPickerProvider =
    Provider<AttachmentPicker>((ref) => FileAttachmentPicker());

/// Opens a file in the device's viewer; a provider so tests can fake it.
typedef FileOpener = Future<void> Function(String name, {Uint8List? bytes, String? path});

final fileOpenerProvider = Provider<FileOpener>((ref) => openFile);

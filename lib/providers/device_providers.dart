import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../models/hr_request.dart';

/// The image picker behind a provider, so tests can swap in a fake one
/// (a real picker opens the phone's gallery/camera, which tests can't do).
final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

/// Picks files to attach to a request.
/// An interface (not FilePicker directly) because FilePicker.pickFiles is
/// static, and static methods can't be replaced by a fake in tests.
abstract class AttachmentPicker {
  /// Opens the system file chooser. Empty list = user cancelled.
  Future<List<Attachment>> pick();
}

/// Real implementation using the file_picker package.
class FileAttachmentPicker implements AttachmentPicker {
  /// Same idea as the HTML: "Attach images or documents".
  static const allowedExtensions = [
    'jpg', 'jpeg', 'png', 'heic', 'webp', // images
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'txt', // documents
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
        ),
    ];
  }
}

final attachmentPickerProvider =
    Provider<AttachmentPicker>((ref) => FileAttachmentPicker());

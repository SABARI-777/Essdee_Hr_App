import 'package:material_ui/material_ui.dart';

import '../../../constants/app_colors.dart';
import '../../../models/models.dart';
import '../../../widgets/widgets.dart';

/// Null callbacks hide the actions.
class AttachmentsCard extends StatelessWidget {
  final List<Attachment> attachments;
  final VoidCallback? onAttach;
  final ValueChanged<int>? onRemove;
  final ValueChanged<Attachment>? onOpen;

  const AttachmentsCard({
    super.key,
    required this.attachments,
    required this.onAttach,
    required this.onRemove,
    this.onOpen,
  });

  bool isImage(String name) =>
      RegExp(r'\.(jpe?g|png|heic|webp)$', caseSensitive: false).hasMatch(name);

  @override
  Widget build(BuildContext context) {
    final remove = onRemove;
    final open = onOpen;
    return FormSectionCard(
      title: 'Attachments',
      children: [
        if (onAttach != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SecondaryButton(
              label: 'Attach images or documents',
              icon: Icons.attach_file_rounded,
              onPressed: onAttach,
            ),
          ),
        if (attachments.isEmpty)
          const Text('No attachments', style: TextStyle(fontSize: 12, color: AppColors.muted))
        else
          for (final (index, file) in attachments.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              onTap: open == null ? null : () => open(file),
              title: Text(file.name),
              leading: Icon(
                isImage(file.name) ? Icons.image_outlined : Icons.description_outlined,
                color: AppColors.mid,
              ),
              subtitle: Text(file.sizeLabel),
              // Removing a file from the server isn't supported here.
              trailing: remove == null || file.isUploaded
                  ? null
                  : IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () => remove(index),
                    ),
            ),
      ],
    );
  }
}

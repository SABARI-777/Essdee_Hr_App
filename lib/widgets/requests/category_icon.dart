import 'package:material_ui/material_ui.dart';

import '../../models/hr_request.dart';

/// Kept outside the model so models stay free of Flutter imports.
extension RequestCategoryIcon on RequestCategory {
  IconData get icon {
    switch (this) {
      case RequestCategory.leave:
        return Icons.event_note_outlined;
      case RequestCategory.permission:
        return Icons.schedule_outlined;
      case RequestCategory.missPunch:
        return Icons.history_rounded;
      case RequestCategory.compOff:
        return Icons.edit_calendar_outlined;
    }
  }
}

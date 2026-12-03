import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/models.dart';
import '../../providers/requests/request_providers.dart';
import '../feedback/dialogs.dart';
import 'request_details_sheet.dart';

/// Opens a request from a notification: the review sheet when [canReview] says it waits for me,
/// otherwise its page. Returns the request, or null when it no longer exists.
Future<HrRequest?> openRequest(
  BuildContext context,
  WidgetRef ref,
  String requestId, {
  required bool Function(HrRequest) canReview,
}) async {
  // Listened, not read: an unwatched auto-dispose lookup could be dropped mid-load.
  final lookup = ref.listenManual(requestByIdProvider(requestId).future, (_, _) {});
  final HrRequest? request;
  try {
    request = await lookup.read();
  } finally {
    lookup.close();
  }
  if (!context.mounted) return request;
  if (request == null) {
    showMessage(context, 'This request is no longer available.');
  } else if (canReview(request)) {
    showRequestDetails(context, ref, request, canReview: true);
  } else {
    context.push('/request/${request.id}');
  }
  return request;
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../utils/formatters.dart';
import '../../models/hr_request.dart';
import '../feedback/async_body.dart';
import '../feedback/dialogs.dart';
import '../layout/section_title.dart';
import '../feedback/status_badge.dart';
import '../../providers/requests/request_providers.dart';

/// Shows Reject / Approve when the request waits for my approval.
Future<void> showRequestDetails(
  BuildContext context,
  WidgetRef ref,
  HrRequest request, {
  required bool canReview,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (sheetContext) => _RequestDetailsSheet(
      request: request,
      canReview: canReview,
      onOpenFull: () {
        Navigator.pop(sheetContext);
        context.push('/request/${request.id}');
      },
      onReview: (decision) async {
        final ok = await reviewWithConfirm(sheetContext, ref, request, decision);
        if (ok && sheetContext.mounted) Navigator.pop(sheetContext);
      },
    ),
  );
}

Future<bool> reviewWithConfirm(
  BuildContext context,
  WidgetRef ref,
  HrRequest request,
  RequestStatus decision,
) async {
  final verb = decision == RequestStatus.approved ? 'Approve' : 'Reject';
  final confirmed = await showConfirm(
    context,
    '$verb request?',
    'This updates the request status.',
  );
  if (!confirmed || !context.mounted) return false;

  // Grab the messenger now: the sheet/page may close before the save ends.
  final messenger = ScaffoldMessenger.of(context);
  try {
    // Blocks the screen: a second tap must not review the request twice.
    await runBusy(context, () => RequestActions(ref).reviewRequest(request.id, decision));
    messenger.showSnackBar(
      SnackBar(content: Text('Request ${decision.label.toLowerCase()}.')),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(readableError(e, "Couldn't update the request. Try again."))),
    );
    return false;
  }
}

/// Asks first, then deletes one of my draft (pending) requests. True when deleted.
Future<bool> deleteDraftWithConfirm(BuildContext context, WidgetRef ref, HrRequest request) async {
  final confirmed = await showConfirm(
    context,
    'Delete request?',
    'This ${request.category.label.toLowerCase()} request will be deleted permanently.',
  );
  if (!confirmed || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await runBusy(context, () => RequestActions(ref).deleteRequest(request.id));
    messenger.showSnackBar(const SnackBar(content: Text('Request deleted.')));
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(readableError(e, "Couldn't delete the request. Try again."))),
    );
    return false;
  }
}

class _RequestDetailsSheet extends StatelessWidget {
  final HrRequest request;
  final bool canReview;
  final VoidCallback onOpenFull;
  final ValueChanged<RequestStatus> onReview;

  const _RequestDetailsSheet({
    required this.request,
    required this.canReview,
    required this.onOpenFull,
    required this.onReview,
  });

  List<Widget> _rows() {
    final r = request;
    final rows = <Widget>[
      KeyValueRow(label: 'ID', text: r.id),
      if (r.category == RequestCategory.leave)
        KeyValueRow(label: 'Leave Type', text: r.type),
      if (r.category == RequestCategory.permission)
        KeyValueRow(label: 'Permission Type', text: r.type),
      KeyValueRow(label: 'Employee', text: r.employee),
    ];
    switch (r.category) {
      case RequestCategory.leave:
        rows.addAll([
          KeyValueRow(
            label: 'Leave Dates',
            text: '${formatNumericDate(r.fromDate)} – '
                '${formatNumericDate(r.toDate ?? r.fromDate)}',
          ),
          if (r.halfDay)
            KeyValueRow(
              label: 'Half Day Date',
              text: formatNumericDate(r.halfDayDate ?? r.fromDate),
            ),
          KeyValueRow(label: 'Total Leave Days', text: formatDays(r.totalDays)),
        ]);
      case RequestCategory.permission:
        rows.add(KeyValueRow(
          label: 'Permission Time',
          text: '${formatNumericDate(r.fromDate)} '
              '${formatTime(r.startTime)} – ${formatTime(r.endTime)}',
        ));
      case RequestCategory.missPunch:
        rows.addAll([
          KeyValueRow(label: 'Date of Miss Punch', text: formatNumericDate(r.fromDate)),
          KeyValueRow(label: 'Punch Time', text: formatTime(r.punchTime)),
          KeyValueRow(label: 'Missed Time', text: r.missedPunch),
        ]);
      case RequestCategory.compOff:
        rows.addAll([
          KeyValueRow(
            label: 'Worked Date',
            text: r.workedDate == null ? '—' : formatNumericDate(r.workedDate!),
          ),
          KeyValueRow(label: 'Leave Date', text: formatNumericDate(r.fromDate)),
          KeyValueRow(
            label: 'Work Time',
            text: '${formatTime(r.startTime)} – ${formatTime(r.endTime)}',
          ),
        ]);
    }
    rows.add(KeyValueRow.widget(
      label: 'Status',
      value: StatusBadge(status: r.status),
      showDivider: false,
    ));
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      request.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Open full application',
                    onPressed: onOpenFull,
                    icon: const Icon(Icons.open_in_full_rounded, size: 18),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
              ..._rows(),
              const SizedBox(height: 10),
              Text(
                request.category == RequestCategory.permission ? 'Purpose' : 'Reason',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.cardBorder),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(request.reason.isEmpty ? '—' : request.reason),
              ),
              if (canReview) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => onReview(RequestStatus.rejected),
                        child: const Text('Reject'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => onReview(RequestStatus.approved),
                        child: const Text('Approve'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

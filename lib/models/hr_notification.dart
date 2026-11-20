import 'hr_request.dart';

enum NotificationKind {
  approval, // someone needs my approval
  update, // my request was approved / rejected
  evaluation, // a new evaluation form was published
}

/// One row in the Notifications page.
class HrNotification {
  final String id;
  final NotificationKind kind;
  final DateTime createdAt;
  final bool read;
  final String? requestId; // null for evaluation
  final RequestCategory? category;
  final String? employee;
  final RequestStatus? status;

  const HrNotification({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.read = false,
    this.requestId,
    this.category,
    this.employee,
    this.status,
  });

  /// "PRIYA needs your approval" / "Leave request approved" / ...
  String get title => switch (kind) {
        NotificationKind.evaluation => 'New evaluation form',
        NotificationKind.approval => '$employee needs your approval',
        NotificationKind.update =>
          '${category!.label} request ${status!.label.toLowerCase()}',
      };

  /// "Leave" / "Self evaluation" (first part of the second line).
  String get group =>
      kind == NotificationKind.evaluation ? 'Self evaluation' : category!.label;
}

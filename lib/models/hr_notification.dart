import 'hr_request.dart';

enum NotificationKind {
  approval,
  update,
  evaluation,
}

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

  HrNotification copyWith({bool? read}) => HrNotification(
        id: id,
        kind: kind,
        createdAt: createdAt,
        read: read ?? this.read,
        requestId: requestId,
        category: category,
        employee: employee,
        status: status,
      );

  String get title => switch (kind) {
        NotificationKind.evaluation => 'New evaluation form',
        NotificationKind.approval => '$employee needs your approval',
        NotificationKind.update =>
          '${category!.label} request ${status!.label.toLowerCase()}',
      };

  String get group =>
      kind == NotificationKind.evaluation ? 'Self evaluation' : category!.label;
}

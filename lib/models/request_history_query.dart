import 'hr_request.dart';

enum RequestHistorySource {
  mine,
  reviewed,
}

/// Value equality: it is a Riverpod family key.
class RequestHistoryQuery {
  final RequestHistorySource source;
  final RequestCategory category;
  final RequestStatus? status; // null -> approved and rejected
  final String? employeeName; // reviewed only
  final DateTime? from; // on or after, by the request's date
  final DateTime? to;

  const RequestHistoryQuery({
    required this.source,
    required this.category,
    this.status,
    this.employeeName,
    this.from,
    this.to,
  });

  @override
  bool operator ==(Object other) =>
      other is RequestHistoryQuery &&
      other.source == source &&
      other.category == category &&
      other.status == status &&
      other.employeeName == employeeName &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(source, category, status, employeeName, from, to);
}

/// [nextStart] counts raw rows, so rows skipped while parsing never shift later pages.
class PageResult<T> {
  final List<T> items;
  final int nextStart;
  final bool hasMore;

  const PageResult({required this.items, required this.nextStart, required this.hasMore});
}

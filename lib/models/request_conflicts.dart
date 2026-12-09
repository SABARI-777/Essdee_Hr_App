import '../utils/formatters.dart';
import 'hr_request.dart';

/// Why [draft] clashes with my other requests, or null when it doesn't. [mine] are my pending and
/// approved requests around its dates; rejected ones and the draft itself are skipped here.
/// Rules: no permission or miss punch on a leave day (a half-day leave allows them), and no leave
/// over one; leaves don't overlap; permissions don't overlap in time (touching is fine), and only one
/// Personal Permission a day (On Duty any number); a miss punch can't fall inside a permission.
String? findConflict(HrRequest draft, Iterable<HrRequest> mine) {
  for (final other in mine) {
    if (other.id == draft.id || other.status == RequestStatus.rejected) continue;
    final message = _conflict(draft, other) ?? _reverse(draft, other);
    if (message != null) return message;
  }
  return null;
}

String? _conflict(HrRequest draft, HrRequest other) {
  final day = _firstSharedDay(draft, other);
  if (day == null) return null;
  final on = formatNumericDate(day);
  return switch ((draft.category, other.category)) {
    (RequestCategory.leave, RequestCategory.leave) => 'You already have a leave on $on.',
    (RequestCategory.permission || RequestCategory.missPunch, RequestCategory.leave)
        when _isFullLeaveDay(other, day) =>
      'You are on leave on $on.',
    (RequestCategory.permission, RequestCategory.permission)
        when draft.type == personalPermission && other.type == personalPermission =>
      'Only one Personal Permission is allowed a day. You already have one on $on.',
    (RequestCategory.permission, RequestCategory.permission) when _timesOverlap(draft, other) =>
      'This overlaps your permission on $on, ${formatTime(other.startTime)}–${formatTime(other.endTime)}.',
    (RequestCategory.missPunch, RequestCategory.permission) when _isInside(draft.punchTime, other) =>
      'The punch time is inside your permission on $on, '
          '${formatTime(other.startTime)}–${formatTime(other.endTime)}.',
    _ => null,
  };
}

/// The same rules seen from the new request: a leave over a permission or miss punch, a permission
/// over a miss punch.
String? _reverse(HrRequest draft, HrRequest other) {
  final day = _firstSharedDay(draft, other);
  if (day == null) return null;
  final on = formatNumericDate(day);
  return switch ((draft.category, other.category)) {
    (RequestCategory.leave, RequestCategory.permission) when _isFullLeaveDay(draft, day) =>
      'You have a permission on $on. Delete it first or choose other dates.',
    (RequestCategory.leave, RequestCategory.missPunch) when _isFullLeaveDay(draft, day) =>
      'You have a miss punch request on $on. Delete it first or choose other dates.',
    (RequestCategory.permission, RequestCategory.missPunch) when _isInside(other.punchTime, draft) =>
      'Your miss punch request on $on at ${formatTime(other.punchTime)} is inside this permission.',
    _ => null,
  };
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _lastDay(HrRequest r) => _dateOnly(r.toDate ?? r.fromDate);

/// The first day both cover, or null.
DateTime? _firstSharedDay(HrRequest a, HrRequest b) {
  final start = _dateOnly(a.fromDate).isAfter(_dateOnly(b.fromDate)) ? _dateOnly(a.fromDate) : _dateOnly(b.fromDate);
  final end = _lastDay(a).isBefore(_lastDay(b)) ? _lastDay(a) : _lastDay(b);
  return start.isAfter(end) ? null : start;
}

/// False on the half day of a half-day leave, which leaves room for a permission or miss punch.
bool _isFullLeaveDay(HrRequest leave, DateTime day) =>
    !leave.halfDay || _dateOnly(leave.halfDayDate ?? leave.fromDate) != day;

int? _minutes(String? hhmm) {
  if (hhmm == null) return null;
  final parts = hhmm.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// 12:00–16:00 and 15:00–19:00 overlap; 12:00–15:00 and 15:00–19:00 only touch.
bool _timesOverlap(HrRequest a, HrRequest b) {
  final (aStart, aEnd, bStart, bEnd) = (_minutes(a.startTime), _minutes(a.endTime), _minutes(b.startTime), _minutes(b.endTime));
  if (aStart == null || aEnd == null || bStart == null || bEnd == null) return false;
  return aStart < bEnd && bStart < aEnd;
}

/// A punch at the permission's start or end time is at its edge, not inside.
bool _isInside(String? punchTime, HrRequest permission) {
  final (punch, start, end) = (_minutes(punchTime), _minutes(permission.startTime), _minutes(permission.endTime));
  if (punch == null || start == null || end == null) return false;
  return start < punch && punch < end;
}

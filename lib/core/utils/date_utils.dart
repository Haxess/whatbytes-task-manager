import 'package:flutter/foundation.dart';

/// TESTING SWITCH: in debug builds the date picker can go back to any past
/// date so overdue behaviour can be tried out. Release builds are always
/// "today onwards". Replace with `false` to turn it off in debug too.
const bool kAllowPastDueDates = kDebugMode;

/// A due date carries a time only when it is not exactly midnight
/// (midnight is how date-only tasks are stored).
bool hasDueTime(DateTime d) => d.hour != 0 || d.minute != 0;

/// True when [due] has passed: an earlier day, or today with a due time that
/// is already behind us.
bool isOverdue(DateTime due, {DateTime? now}) {
  final n = now ?? DateTime.now();
  if (daysBetween(n, due) < 0) return true;
  return daysBetween(n, due) == 0 && hasDueTime(due) && due.isBefore(n);
}

/// Strips the time part, keeping the local calendar day.
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole calendar days from [from] to [to] (DST safe).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Buckets used to group the task list, in display order (earliest first).
enum DueGroup {
  past('Past due'),
  today('Today'),
  tomorrow('Tomorrow'),
  thisWeek('This week'),
  later('Later');

  const DueGroup(this.label);

  final String label;
}

/// Decides which group a due date belongs to. Every past date goes in
/// [DueGroup.past], done or not, so the list stays in strict date order.
DueGroup dueGroupFor(DateTime due, {DateTime? now}) {
  final diff = daysBetween(now ?? DateTime.now(), due);
  if (diff < 0) return DueGroup.past;
  if (diff == 0) return DueGroup.today;
  if (diff == 1) return DueGroup.tomorrow;
  if (diff <= 7) return DueGroup.thisWeek;
  return DueGroup.later;
}

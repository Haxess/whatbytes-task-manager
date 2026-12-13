import '../../../../core/utils/date_utils.dart';
import '../../domain/entities/task.dart';

/// Splits an already date-sorted list into the sections shown on the home
/// screen. Empty sections are dropped; order inside a section is preserved.
List<MapEntry<DueGroup, List<Task>>> groupTasks(
  List<Task> sortedTasks, {
  DateTime? now,
}) {
  final result = <MapEntry<DueGroup, List<Task>>>[];
  for (final group in DueGroup.values) {
    final items = sortedTasks
        .where((t) => dueGroupFor(t.dueDate, now: now) == group)
        .toList();
    if (items.isNotEmpty) result.add(MapEntry(group, items));
  }
  return result;
}

import 'package:flutter_test/flutter_test.dart';
import 'package:whatbytes/core/utils/date_utils.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/presentation/utils/task_grouping.dart';

void main() {
  final now = DateTime(2026, 12, 13, 15, 30);

  group('dueGroupFor', () {
    test('today, tomorrow, this week and later', () {
      expect(dueGroupFor(DateTime(2026, 12, 13), now: now), DueGroup.today);
      expect(dueGroupFor(DateTime(2026, 12, 14), now: now), DueGroup.tomorrow);
      expect(dueGroupFor(DateTime(2026, 12, 20), now: now), DueGroup.thisWeek);
      expect(dueGroupFor(DateTime(2026, 12, 21), now: now), DueGroup.later);
    });

    test('any past date is past due', () {
      expect(dueGroupFor(DateTime(2026, 12, 10), now: now), DueGroup.past);
    });

    test('time of day does not change the group', () {
      expect(
        dueGroupFor(DateTime(2026, 12, 13, 0, 5), now: now),
        DueGroup.today,
      );
    });
  });

  test('groups keep strict earliest-to-latest order', () {
    Task t(String id, DateTime due, {bool done = false}) => Task(
      id: id,
      title: id,
      description: '',
      dueDate: due,
      priority: TaskPriority.low,
      isCompleted: done,
    );
    final sorted = [
      t('pastDone', DateTime(2026, 12, 1), done: true),
      t('pastOpen', DateTime(2026, 12, 5)),
      t('today', DateTime(2026, 12, 13)),
      t('later', DateTime(2027, 1, 1)),
    ];
    final flat = groupTasks(
      sorted,
      now: now,
    ).expand((e) => e.value.map((x) => x.id)).toList();
    expect(flat, ['pastDone', 'pastOpen', 'today', 'later']);
  });
}

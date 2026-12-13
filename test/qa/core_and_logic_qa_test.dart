import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/utils/date_utils.dart';
import 'package:whatbytes/core/utils/validators.dart';
import 'package:whatbytes/features/tasks/data/models/task_model.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/entities/task_filter.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_state.dart';
import 'package:whatbytes/features/tasks/presentation/utils/task_grouping.dart';

// Mocking a sealed Firestore type is fine for a test double.
// ignore: subtype_of_sealed_class
class _MockDoc extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}

// ignore: subtype_of_sealed_class
class _MockMeta extends Mock implements SnapshotMetadata {}

_MockDoc _doc({bool pending = false}) {
  final meta = _MockMeta();
  when(() => meta.hasPendingWrites).thenReturn(pending);
  final doc = _MockDoc();
  when(() => doc.metadata).thenReturn(meta);
  return doc;
}

Task _t(
  String id, {
  String title = 'Task',
  String description = '',
  DateTime? due,
  TaskPriority priority = TaskPriority.medium,
  bool done = false,
}) => Task(
  id: id,
  title: title,
  description: description,
  dueDate: due ?? DateTime(2099, 1, 1),
  priority: priority,
  isCompleted: done,
);

TaskListState _state(List<Task> tasks, {String query = '', TaskFilter? f}) =>
    TaskListState(
      status: TaskListStatus.success,
      allTasks: tasks,
      query: query,
      filter: f ?? const TaskFilter(),
    );

void main() {
  group('Validators.email', () {
    test('null and blank are rejected with the "enter" message', () {
      expect(Validators.email(null), 'Please enter your email.');
      expect(Validators.email('   '), 'Please enter your email.');
    });

    test('surrounding whitespace is tolerated', () {
      expect(Validators.email('  a@b.com  '), isNull);
    });

    for (final bad in [
      'a@b',
      '@b.com',
      'a@.com',
      'a b@c.com',
      'a@@b.com',
      'plain',
    ]) {
      test('rejects "$bad"', () {
        expect(Validators.email(bad), 'Please enter a valid email address.');
      });
    }

    test('rejects consecutive dots in the domain (a@b..com)', () {
      expect(Validators.email('a@b..com'), isNotNull);
    });

    test('rejects a trailing dot in the domain (a@b.com.)', () {
      expect(Validators.email('a@b.com.'), isNotNull);
    });
  });

  group('Validators.password', () {
    test('5 chars rejected, 6 accepted (boundary)', () {
      expect(Validators.password('12345'), isNotNull);
      expect(Validators.password('123456'), isNull);
    });

    test('null / empty rejected', () {
      expect(Validators.password(null), 'Please enter your password.');
      expect(Validators.password(''), 'Please enter your password.');
    });

    // ASSUMPTION: an all-spaces password is not a real password.
    test('whitespace-only password is rejected', () {
      expect(Validators.password('      '), isNotNull);
    });
  });

  group('Validators.confirmPassword / required', () {
    test('mismatch and case difference are rejected', () {
      final v = Validators.confirmPassword(() => 'Secret1');
      expect(v('secret1'), 'Passwords do not match.');
      expect(v('Secret1'), isNull);
      expect(v(''), 'Please confirm your password.');
      expect(v(null), 'Please confirm your password.');
    });

    test('required rejects null, empty and whitespace-only', () {
      for (final v in [null, '', '   ', '\n\t']) {
        expect(Validators.required(v, field: 'Title'), 'Title is required.');
      }
      expect(Validators.required(' x '), isNull);
    });
  });

  group('date utils', () {
    final now = DateTime(2026, 12, 14, 10, 0);

    test('isOverdue: yesterday yes, today date-only no', () {
      expect(isOverdue(DateTime(2026, 12, 13), now: now), isTrue);
      expect(isOverdue(DateTime(2026, 12, 14), now: now), isFalse);
    });

    test('isOverdue: today with a time is judged by the clock', () {
      expect(isOverdue(DateTime(2026, 12, 14, 9, 59), now: now), isTrue);
      expect(isOverdue(DateTime(2026, 12, 14, 10, 0), now: now), isFalse);
      expect(isOverdue(DateTime(2026, 12, 14, 10, 1), now: now), isFalse);
    });

    test('isOverdue: tomorrow just after midnight is not overdue', () {
      expect(isOverdue(DateTime(2026, 12, 15, 0, 1), now: now), isFalse);
    });

    test('isOverdue at 23:59 for a 23:58 due time', () {
      expect(
        isOverdue(
          DateTime(2026, 12, 14, 23, 58),
          now: DateTime(2026, 12, 14, 23, 59),
        ),
        isTrue,
      );
    });

    test('hasDueTime: only exact midnight means "no time"', () {
      expect(hasDueTime(DateTime(2026, 12, 14)), isFalse);
      expect(hasDueTime(DateTime(2026, 12, 14, 0, 1)), isTrue);
      expect(hasDueTime(DateTime(2026, 12, 14, 12, 0)), isTrue);
    });

    test('daysBetween across year end, leap day and DST weekends', () {
      expect(daysBetween(DateTime(2026, 12, 31), DateTime(2027, 1, 1)), 1);
      expect(daysBetween(DateTime(2028, 2, 28), DateTime(2028, 3, 1)), 2);
      expect(daysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 29)), 1);
      expect(daysBetween(DateTime(2026, 10, 25), DateTime(2026, 10, 26)), 1);
      expect(daysBetween(DateTime(2026, 12, 14), DateTime(2026, 12, 14)), 0);
      expect(daysBetween(DateTime(2026, 12, 14), DateTime(2026, 12, 10)), -4);
    });

    test('dueGroupFor boundaries: +7 is this week, +8 is later', () {
      expect(dueGroupFor(DateTime(2026, 12, 21), now: now), DueGroup.thisWeek);
      expect(dueGroupFor(DateTime(2026, 12, 22), now: now), DueGroup.later);
    });

    test('dueGroupFor ignores the clock time of "now" (23:59)', () {
      final late = DateTime(2026, 12, 14, 23, 59);
      expect(dueGroupFor(DateTime(2026, 12, 15), now: late), DueGroup.tomorrow);
      expect(dueGroupFor(DateTime(2026, 12, 14), now: late), DueGroup.today);
    });

    test('dateOnly strips time and keeps the local day', () {
      expect(
        dateOnly(DateTime(2026, 12, 14, 23, 59, 59)),
        DateTime(2026, 12, 14),
      );
    });

    // The switch exists only for manual testing: it may be on in debug, but
    // must never be on in a release build.
    test('kAllowPastDueDates testing switch is never on in release', () {
      expect(kAllowPastDueDates, kDebugMode);
    });

    test('an empty task list produces no groups', () {
      expect(groupTasks(const []), isEmpty);
    });
  });

  group('search (visibleTasks)', () {
    test('regex metacharacters are literal text, not patterns', () {
      final s = _state([
        _t('a', title: 'Buy milk'),
        _t('b', title: 'a+b (c)'),
      ], query: '.*');
      expect(s.visibleTasks, isEmpty);
      expect(
        _state([_t('b', title: 'a+b (c)')], query: '(c)').visibleTasks.length,
        1,
      );
    });

    test('whitespace-only query matches everything', () {
      expect(
        _state([_t('a'), _t('b')], query: '  \t\n ').visibleTasks.length,
        2,
      );
    });

    test('matches description as well as title', () {
      final s = _state([
        _t('a', title: 'x', description: 'call mom'),
      ], query: 'MOM');
      expect(s.visibleTasks.map((t) => t.id), ['a']);
    });

    test('unicode and emoji are searchable, case-insensitively', () {
      final s = _state([
        _t('a', title: 'École trip'),
        _t('b', title: 'Party 🎉'),
        _t('c', title: 'गृहकार्य'),
      ]);
      expect(s.copyWith(query: 'école').visibleTasks.map((t) => t.id), ['a']);
      expect(s.copyWith(query: '🎉').visibleTasks.map((t) => t.id), ['b']);
      expect(s.copyWith(query: 'गृह').visibleTasks.map((t) => t.id), ['c']);
    });

    test('words may be separated by tabs/newlines and appear in any order', () {
      final s = _state([_t('a', title: 'Buy milk')], query: 'milk\n\tbuy');
      expect(s.visibleTasks.length, 1);
    });

    test('search is combined (AND) with filters', () {
      final s = _state(
        [
          _t('a', title: 'milk', priority: TaskPriority.high),
          _t('b', title: 'milk', priority: TaskPriority.low),
        ],
        query: 'milk',
        f: const TaskFilter(priority: TaskPriority.high),
      );
      expect(s.visibleTasks.map((t) => t.id), ['a']);
    });

    test('same day orders by time of day, then title case-insensitively', () {
      final s = _state([
        _t('late', title: 'a', due: DateTime(2099, 1, 1, 18)),
        _t('early', title: 'z', due: DateTime(2099, 1, 1, 8)),
        _t('B', title: 'banana', due: DateTime(2099, 1, 2)),
        _t('A', title: 'Apple', due: DateTime(2099, 1, 2)),
      ]);
      expect(s.visibleTasks.map((t) => t.id), ['early', 'late', 'A', 'B']);
    });

    test('result is cached per state and does not mutate allTasks order', () {
      final tasks = [
        _t('b', due: DateTime(2099, 1, 2)),
        _t('a', due: DateTime(2099, 1, 1)),
      ];
      final s = _state(tasks);
      expect(identical(s.visibleTasks, s.visibleTasks), isTrue);
      expect(tasks.map((t) => t.id), ['b', 'a']);
    });

    test('10,000 tasks filter and sort in well under a second', () {
      final tasks = List.generate(
        10000,
        (i) => _t('$i', title: 'Task $i', due: DateTime(2099, 1, 1 + i % 28)),
      );
      final sw = Stopwatch()..start();
      final n = _state(tasks, query: 'task 99').visibleTasks.length;
      sw.stop();
      expect(n, greaterThan(0));
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });
  });

  group('TaskFilter', () {
    test('past due: excludes completed, future, and date-only today', () {
      final today = dateOnly(DateTime.now());
      const f = TaskFilter(status: TaskStatusFilter.pastDue);
      expect(f.matches(_t('a', due: DateTime(2020, 1, 1))), isTrue);
      expect(
        f.matches(_t('b', due: DateTime(2020, 1, 1), done: true)),
        isFalse,
      );
      expect(f.matches(_t('c', due: today)), isFalse);
      expect(f.matches(_t('d', due: DateTime(2099, 1, 1))), isFalse);
    });

    test('past due + priority are ANDed', () {
      const f = TaskFilter(
        status: TaskStatusFilter.pastDue,
        priority: TaskPriority.high,
      );
      expect(
        f.matches(
          _t('a', due: DateTime(2020, 1, 1), priority: TaskPriority.low),
        ),
        isFalse,
      );
    });

    test('copyWith keeps values and can clear priority', () {
      const f = TaskFilter(
        priority: TaskPriority.high,
        status: TaskStatusFilter.pastDue,
      );
      expect(f.copyWith().priority, TaskPriority.high);
      expect(f.copyWith(clearPriority: true).priority, isNull);
      expect(f.copyWith(clearPriority: true).status, TaskStatusFilter.pastDue);
    });
  });

  group('TaskModel', () {
    test('toMap/fromFirestore round-trips every field incl. time of day', () {
      final task = _t(
        'id1',
        title: 'T',
        description: 'D',
        due: DateTime(2026, 12, 14, 17, 30),
        priority: TaskPriority.high,
        done: true,
      );
      final map = TaskModel.fromEntity(task).toMap();
      final doc = _doc();
      when(() => doc.id).thenReturn('id1');
      when(doc.data).thenReturn(map);
      final parsed = TaskModel.fromFirestore(doc);
      // Compare as a plain Task: Equatable also compares runtime types.
      expect(
        Task(
          id: parsed.id,
          title: parsed.title,
          description: parsed.description,
          dueDate: parsed.dueDate,
          priority: parsed.priority,
          isCompleted: parsed.isCompleted,
        ),
        task,
      );
    });

    test('unknown priority string falls back to medium, no crash', () {
      final doc = _doc();
      when(() => doc.id).thenReturn('x');
      when(doc.data).thenReturn({
        'title': 't',
        'dueDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'priority': 'urgent!!',
      });
      expect(TaskModel.fromFirestore(doc).priority, TaskPriority.medium);
    });

    test('wrong field types do not crash parsing (title as number)', () {
      final doc = _doc();
      when(() => doc.id).thenReturn('x');
      when(doc.data).thenReturn({
        'title': 42,
        'dueDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });
      expect(() => TaskModel.fromFirestore(doc), returnsNormally);
    });

    // ASSUMPTION: a task with a missing/corrupt dueDate must not be silently
    // given "now" - that makes it look freshly due today and hides the
    // corruption.
    test('missing dueDate is not silently replaced by the current time', () {
      final doc = _doc();
      when(() => doc.id).thenReturn('x');
      when(doc.data).thenReturn({'title': 't'});
      final due = TaskModel.fromFirestore(doc).dueDate;
      expect(
        DateTime.now().difference(due).abs(),
        greaterThan(const Duration(minutes: 1)),
      );
    });

    test('null document data yields an empty task instead of throwing', () {
      final doc = _doc();
      when(() => doc.id).thenReturn('x');
      when(doc.data).thenReturn(null);
      expect(() => TaskModel.fromFirestore(doc), returnsNormally);
    });

    test('pending-write metadata marks the task as not yet synced', () {
      final doc = _doc(pending: true);
      when(() => doc.id).thenReturn('x');
      when(doc.data).thenReturn({
        'title': 't',
        'dueDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
      });
      expect(TaskModel.fromFirestore(doc).isPendingSync, isTrue);
    });
  });
}

import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/error/failures.dart';
import 'package:whatbytes/core/result.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/entities/task_filter.dart';
import 'package:whatbytes/features/tasks/domain/usecases/task_usecases.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_bloc.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_event.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_state.dart';

class MockWatchTasks extends Mock implements WatchTasks {}

class MockToggleTaskStatus extends Mock implements ToggleTaskStatus {}

class MockDeleteTask extends Mock implements DeleteTask {}

class MockUpdateTask extends Mock implements UpdateTask {}

Task _task(
  String id, {
  required DateTime due,
  TaskPriority priority = TaskPriority.medium,
  bool done = false,
  String title = 'Task',
}) => Task(
  id: id,
  title: title,
  description: '',
  dueDate: due,
  priority: priority,
  isCompleted: done,
);

void main() {
  late MockWatchTasks watchTasks;
  late MockToggleTaskStatus toggle;
  late MockDeleteTask delete;
  late MockUpdateTask update;

  final late1 = _task('late', due: DateTime(2026, 12, 20), title: 'Later');
  final soon = _task(
    'soon',
    due: DateTime(2026, 12, 14),
    priority: TaskPriority.high,
    title: 'Soon',
  );
  final done = _task(
    'done',
    due: DateTime(2026, 12, 15),
    done: true,
    title: 'Finished',
  );

  setUp(() {
    watchTasks = MockWatchTasks();
    toggle = MockToggleTaskStatus();
    delete = MockDeleteTask();
    update = MockUpdateTask();
    when(() => watchTasks('uid'))
        .thenAnswer((_) => Stream.value(Ok<List<Task>>([late1, soon, done])));
  });

  TaskListBloc build() => TaskListBloc(
    userId: 'uid',
    watchTasks: watchTasks,
    toggleTaskStatus: toggle,
    deleteTask: delete,
    updateTask: update,
  );

  blocTest<TaskListBloc, TaskListState>(
    'loads tasks sorted by due date, earliest first',
    build: build,
    act: (bloc) => bloc.add(const TaskListSubscriptionRequested()),
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.status, TaskListStatus.success);
      expect(bloc.state.visibleTasks.map((t) => t.id), [
        'soon',
        'done',
        'late',
      ]);
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'filters by priority',
    build: build,
    act: (bloc) => bloc
      ..add(const TaskListSubscriptionRequested())
      ..add(const TaskFilterChanged(TaskFilter(priority: TaskPriority.high))),
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.visibleTasks.map((t) => t.id), ['soon']);
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'filters by status',
    build: build,
    act: (bloc) => bloc
      ..add(const TaskListSubscriptionRequested())
      ..add(
        const TaskFilterChanged(TaskFilter(status: TaskStatusFilter.completed)),
      ),
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.visibleTasks.map((t) => t.id), ['done']);
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'search narrows the list by title',
    build: build,
    act: (bloc) => bloc
      ..add(const TaskListSubscriptionRequested())
      ..add(const TaskSearchChanged('fini')),
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.visibleTasks.map((t) => t.id), ['done']);
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'surfaces a failure when the stream errors',
    setUp: () {
      when(() => watchTasks('uid')).thenAnswer(
        (_) => Stream.value(const Err<List<Task>>(ServerFailure('boom'))),
      );
    },
    build: build,
    act: (bloc) => bloc.add(const TaskListSubscriptionRequested()),
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.status, TaskListStatus.failure);
      expect(bloc.state.errorMessage, 'boom');
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'delete removes the task right away and calls the use case',
    setUp: () {
      when(() => delete('uid', 'soon'))
          .thenAnswer((_) async => const Ok<void>(null));
    },
    build: build,
    act: (bloc) async {
      bloc.add(const TaskListSubscriptionRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(TaskDeleted(soon));
    },
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.allTasks.any((t) => t.id == 'soon'), isFalse);
      verify(() => delete('uid', 'soon')).called(1);
    },
  );

  blocTest<TaskListBloc, TaskListState>(
    'a failed delete puts the task back and reports the error',
    setUp: () {
      when(() => delete('uid', 'soon'))
          .thenAnswer((_) async => const Err<void>(ServerFailure('nope')));
    },
    build: build,
    act: (bloc) async {
      bloc.add(const TaskListSubscriptionRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(TaskDeleted(soon));
    },
    wait: const Duration(milliseconds: 80),
    verify: (bloc) {
      expect(bloc.state.allTasks.any((t) => t.id == 'soon'), isTrue);
      expect(bloc.state.errorMessage, 'nope');
    },
  );

  test(
    'search matches every word in any order, across title and description',
    () {
      final milk = _task(
        'milk',
        due: DateTime(2026, 12, 14),
        title: 'Buy milk',
      );
      final state = TaskListState(
        status: TaskListStatus.success,
        allTasks: [milk, soon],
        query: '  MILK  buy ',
      );
      expect(state.visibleTasks.map((t) => t.id), ['milk']);
      expect(state.copyWith(query: 'milk eggs').visibleTasks, isEmpty);
    },
  );

  test('past due filter keeps only unfinished overdue tasks', () {
    final old = _task('old', due: DateTime(2020, 1, 1));
    final oldDone = _task('oldDone', due: DateTime(2020, 1, 1), done: true);
    final future = _task('future', due: DateTime(2099, 1, 1));
    const filter = TaskFilter(status: TaskStatusFilter.pastDue);
    expect([old, oldDone, future].where(filter.matches).map((t) => t.id), [
      'old',
    ]);
  });
}

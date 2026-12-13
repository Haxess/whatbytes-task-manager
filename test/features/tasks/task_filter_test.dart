import 'package:flutter_test/flutter_test.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/entities/task_filter.dart';

Task _task({TaskPriority priority = TaskPriority.medium, bool done = false}) =>
    Task(
      id: '1',
      title: 't',
      description: '',
      dueDate: DateTime(2026, 12, 13),
      priority: priority,
      isCompleted: done,
    );

void main() {
  test('default filter matches everything and is inactive', () {
    const filter = TaskFilter();
    expect(filter.isActive, isFalse);
    expect(filter.matches(_task()), isTrue);
    expect(filter.matches(_task(done: true)), isTrue);
  });

  test('priority filter', () {
    const filter = TaskFilter(priority: TaskPriority.high);
    expect(filter.isActive, isTrue);
    expect(filter.matches(_task(priority: TaskPriority.high)), isTrue);
    expect(filter.matches(_task(priority: TaskPriority.low)), isFalse);
  });

  test('status filter', () {
    const pending = TaskFilter(status: TaskStatusFilter.pending);
    const completed = TaskFilter(status: TaskStatusFilter.completed);
    expect(pending.matches(_task()), isTrue);
    expect(pending.matches(_task(done: true)), isFalse);
    expect(completed.matches(_task(done: true)), isTrue);
    expect(completed.matches(_task()), isFalse);
  });

  test('priority and status combine', () {
    const filter = TaskFilter(
      priority: TaskPriority.low,
      status: TaskStatusFilter.completed,
    );
    expect(
      filter.matches(_task(priority: TaskPriority.low, done: true)),
      isTrue,
    );
    expect(filter.matches(_task(priority: TaskPriority.low)), isFalse);
    expect(
      filter.matches(_task(priority: TaskPriority.high, done: true)),
      isFalse,
    );
  });
}

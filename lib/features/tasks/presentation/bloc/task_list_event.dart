import 'package:equatable/equatable.dart';

import '../../domain/entities/task.dart';
import '../../domain/entities/task_filter.dart';

sealed class TaskListEvent extends Equatable {
  const TaskListEvent();

  @override
  List<Object?> get props => [];
}

final class TaskListSubscriptionRequested extends TaskListEvent {
  const TaskListSubscriptionRequested();
}

final class TaskFilterChanged extends TaskListEvent {
  const TaskFilterChanged(this.filter);

  final TaskFilter filter;

  @override
  List<Object?> get props => [filter];
}

final class TaskSearchChanged extends TaskListEvent {
  const TaskSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class TaskToggled extends TaskListEvent {
  const TaskToggled(this.task);

  final Task task;

  @override
  List<Object?> get props => [task];
}

final class TaskDeleted extends TaskListEvent {
  const TaskDeleted(this.task);

  final Task task;

  @override
  List<Object?> get props => [task];
}

final class TaskRestored extends TaskListEvent {
  const TaskRestored(this.task);

  final Task task;

  @override
  List<Object?> get props => [task];
}

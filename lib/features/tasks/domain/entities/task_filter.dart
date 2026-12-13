import 'package:equatable/equatable.dart';

import '../../../../core/utils/date_utils.dart';
import 'task.dart';

enum TaskStatusFilter {
  all('All'),
  pending('Pending'),
  pastDue('Past due'),
  completed('Completed');

  const TaskStatusFilter(this.label);

  final String label;
}

class TaskFilter extends Equatable {
  const TaskFilter({this.priority, this.status = TaskStatusFilter.all});

  /// `null` means "any priority".
  final TaskPriority? priority;
  final TaskStatusFilter status;

  bool get isActive => priority != null || status != TaskStatusFilter.all;

  bool matches(Task task) {
    if (priority != null && task.priority != priority) return false;
    return switch (status) {
      TaskStatusFilter.all => true,
      TaskStatusFilter.pending => !task.isCompleted,
      TaskStatusFilter.pastDue => !task.isCompleted && isOverdue(task.dueDate),
      TaskStatusFilter.completed => task.isCompleted,
    };
  }

  TaskFilter copyWith({
    TaskPriority? priority,
    bool clearPriority = false,
    TaskStatusFilter? status,
  }) {
    return TaskFilter(
      priority: clearPriority ? null : (priority ?? this.priority),
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => [priority, status];
}

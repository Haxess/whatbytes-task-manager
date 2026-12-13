import 'package:equatable/equatable.dart';

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);

  final String label;
}

/// Field limits shared by the form, the save logic and `firestore.rules`
/// (which allows title <= 200 and description <= 5000; the app is stricter
/// on titles). Keep them in step with the rules.
abstract final class TaskLimits {
  static const int title = 80;
  static const int description = 5000;
}

class Task extends Equatable {
  const Task({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.priority,
    this.isCompleted = false,
    this.isPendingSync = false,
  });

  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final TaskPriority priority;
  final bool isCompleted;

  /// True while this task's latest change is only saved on the device and
  /// has not been confirmed by the server yet.
  final bool isPendingSync;

  Task copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? dueDate,
    TaskPriority? priority,
    bool? isCompleted,
    bool? isPendingSync,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      isPendingSync: isPendingSync ?? this.isPendingSync,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    dueDate,
    priority,
    isCompleted,
    isPendingSync,
  ];
}

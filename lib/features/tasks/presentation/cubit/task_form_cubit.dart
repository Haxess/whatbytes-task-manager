import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result.dart';
import '../../domain/entities/task.dart';
import '../../domain/usecases/task_usecases.dart';

enum TaskFormStatus { initial, submitting, success, failure }

class TaskFormState extends Equatable {
  const TaskFormState({
    this.status = TaskFormStatus.initial,
    this.errorMessage,
  });

  final TaskFormStatus status;
  final String? errorMessage;

  @override
  List<Object?> get props => [status, errorMessage];
}

/// Saves a new or edited task. Field validation stays in the form widget.
class TaskFormCubit extends Cubit<TaskFormState> {
  TaskFormCubit({
    required this._userId,
    required this._addTask,
    required this._updateTask,
  }) : super(const TaskFormState());

  final String _userId;
  final AddTask _addTask;
  final UpdateTask _updateTask;

  Future<void> submit({
    Task? existing,
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
  }) async {
    // Ignore a second submit while the first is still saving.
    if (state.status == TaskFormStatus.submitting) return;
    if (title.trim().isEmpty) {
      emit(
        const TaskFormState(
          status: TaskFormStatus.failure,
          errorMessage: 'Title is required.',
        ),
      );
      return;
    }
    final tooLong = title.trim().length > TaskLimits.title
        ? 'Title must be at most ${TaskLimits.title} characters.'
        : description.trim().length > TaskLimits.description
        ? 'Description must be at most ${TaskLimits.description} characters.'
        : null;
    if (tooLong != null) {
      emit(
        TaskFormState(status: TaskFormStatus.failure, errorMessage: tooLong),
      );
      return;
    }
    emit(const TaskFormState(status: TaskFormStatus.submitting));

    final task = Task(
      id: existing?.id ?? '',
      title: title.trim(),
      description: description.trim(),
      dueDate: dueDate,
      priority: priority,
      isCompleted: existing?.isCompleted ?? false,
    );

    final Result<void> result;
    try {
      result = existing == null
          ? await _addTask(_userId, task)
          : await _updateTask(_userId, task);
    } catch (_) {
      // Never leave the form stuck on "saving".
      emit(
        const TaskFormState(
          status: TaskFormStatus.failure,
          errorMessage: 'Something went wrong. Please try again.',
        ),
      );
      return;
    }

    result.fold(
      (failure) => emit(
        TaskFormState(
          status: TaskFormStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (_) => emit(const TaskFormState(status: TaskFormStatus.success)),
    );
  }
}

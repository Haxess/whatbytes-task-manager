import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result.dart';
import '../../domain/entities/task.dart';
import '../../domain/usecases/task_usecases.dart';
import 'task_list_event.dart';
import 'task_list_state.dart';

class TaskListBloc extends Bloc<TaskListEvent, TaskListState> {
  TaskListBloc({
    required this._userId,
    required this._watchTasks,
    required this._toggleTaskStatus,
    required this._deleteTask,
    required this._updateTask,
  }) : super(const TaskListState()) {
    on<TaskListSubscriptionRequested>(_onSubscriptionRequested);
    on<TaskFilterChanged>(
      (event, emit) => emit(state.copyWith(filter: event.filter)),
    );
    on<TaskSearchChanged>(
      (event, emit) => emit(state.copyWith(query: event.query)),
    );
    on<TaskToggled>(_onToggled);
    on<TaskDeleted>(_onDeleted);
    on<TaskRestored>(_onRestored);
  }

  final String _userId;
  final WatchTasks _watchTasks;
  final ToggleTaskStatus _toggleTaskStatus;
  final DeleteTask _deleteTask;
  final UpdateTask _updateTask;

  /// Firestore pushes every change (including our own writes) through this
  /// stream, so add/edit/toggle never need to touch the list by hand.
  Future<void> _onSubscriptionRequested(
    TaskListSubscriptionRequested event,
    Emitter<TaskListState> emit,
  ) async {
    emit(state.copyWith(status: TaskListStatus.loading, clearError: true));
    await emit.forEach<Result<List<Task>>>(
      _watchTasks(_userId),
      onData: (result) => result.fold(
        (failure) => state.copyWith(
          status: TaskListStatus.failure,
          errorMessage: failure.message,
        ),
        (tasks) => state.copyWith(
          status: TaskListStatus.success,
          allTasks: tasks,
          clearError: true,
        ),
      ),
    );
  }

  Future<void> _onToggled(
    TaskToggled event,
    Emitter<TaskListState> emit,
  ) async {
    emit(state.copyWith(clearError: true));
    final result = await _toggleTaskStatus(_userId, event.task);
    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (_) {},
    );
  }

  Future<void> _onDeleted(
    TaskDeleted event,
    Emitter<TaskListState> emit,
  ) async {
    // Remove it right away so a swiped Dismissible leaves the tree at once.
    emit(
      state.copyWith(
        clearError: true,
        allTasks: state.allTasks.where((t) => t.id != event.task.id).toList(),
      ),
    );
    final result = await _deleteTask(_userId, event.task.id);
    result.fold(
      (failure) => emit(
        state.copyWith(
          // The stream may already have put it back; never add it twice.
          allTasks: state.allTasks.any((t) => t.id == event.task.id)
              ? state.allTasks
              : [...state.allTasks, event.task],
          errorMessage: failure.message,
        ),
      ),
      (_) {},
    );
  }

  Future<void> _onRestored(
    TaskRestored event,
    Emitter<TaskListState> emit,
  ) async {
    emit(state.copyWith(clearError: true));
    final result = await _updateTask(_userId, event.task);
    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (_) {},
    );
  }
}

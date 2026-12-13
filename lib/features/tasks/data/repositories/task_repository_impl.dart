import 'package:firebase_core/firebase_core.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result.dart';
import '../../domain/entities/task.dart';
import '../../domain/repositories/task_repository.dart';
import '../datasources/task_remote_data_source.dart';
import '../models/task_model.dart';

class TaskRepositoryImpl implements TaskRepository {
  TaskRepositoryImpl(this._remote);

  final TaskRemoteDataSource _remote;

  @override
  Stream<Result<List<Task>>> watchTasks(String userId) async* {
    try {
      await for (final tasks in _remote.watchTasks(userId)) {
        yield Ok<List<Task>>(tasks);
      }
    } catch (e) {
      yield Err<List<Task>>(_failureFrom(e));
    }
  }

  @override
  Future<Result<void>> addTask(String userId, Task task) =>
      _guard(() => _remote.addTask(userId, TaskModel.fromEntity(task)));

  @override
  Future<Result<void>> updateTask(String userId, Task task) =>
      _guard(() => _remote.updateTask(userId, TaskModel.fromEntity(task)));

  @override
  Future<Result<void>> deleteTask(String userId, String taskId) =>
      _guard(() => _remote.deleteTask(userId, taskId));

  @override
  Future<Result<void>> setCompleted(
    String userId,
    String taskId, {
    required bool isCompleted,
  }) => _guard(() => _remote.setCompleted(userId, taskId, isCompleted));

  Future<Result<void>> _guard(Future<void> Function() action) async {
    try {
      await action();
      return const Ok<void>(null);
    } catch (e) {
      return Err<void>(_failureFrom(e));
    }
  }

  static Failure _failureFrom(Object error) {
    if (error is FirebaseException) {
      if (error.code == 'permission-denied') {
        return const ServerFailure('You do not have permission to do that.');
      }
      if (error.code == 'unavailable') {
        return const ServerFailure('No internet connection.');
      }
    }
    return const ServerFailure('Something went wrong. Please try again.');
  }
}

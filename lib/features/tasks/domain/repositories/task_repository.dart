import '../../../../core/result.dart';
import '../entities/task.dart';

abstract interface class TaskRepository {
  /// Live list of the user's tasks, earliest due date first.
  Stream<Result<List<Task>>> watchTasks(String userId);

  Future<Result<void>> addTask(String userId, Task task);

  /// Upserts by id, so it also restores a task after "Undo".
  Future<Result<void>> updateTask(String userId, Task task);

  Future<Result<void>> deleteTask(String userId, String taskId);

  Future<Result<void>> setCompleted(
    String userId,
    String taskId, {
    required bool isCompleted,
  });
}

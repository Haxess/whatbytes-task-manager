import '../../../../core/result.dart';
import '../entities/task.dart';
import '../repositories/task_repository.dart';

class WatchTasks {
  const WatchTasks(this._repository);
  final TaskRepository _repository;

  Stream<Result<List<Task>>> call(String userId) =>
      _repository.watchTasks(userId);
}

class AddTask {
  const AddTask(this._repository);
  final TaskRepository _repository;

  Future<Result<void>> call(String userId, Task task) =>
      _repository.addTask(userId, task);
}

class UpdateTask {
  const UpdateTask(this._repository);
  final TaskRepository _repository;

  Future<Result<void>> call(String userId, Task task) =>
      _repository.updateTask(userId, task);
}

class DeleteTask {
  const DeleteTask(this._repository);
  final TaskRepository _repository;

  Future<Result<void>> call(String userId, String taskId) =>
      _repository.deleteTask(userId, taskId);
}

class ToggleTaskStatus {
  const ToggleTaskStatus(this._repository);
  final TaskRepository _repository;

  Future<Result<void>> call(String userId, Task task) =>
      _repository.setCompleted(userId, task.id, isCompleted: !task.isCompleted);
}

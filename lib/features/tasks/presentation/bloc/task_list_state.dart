import 'package:equatable/equatable.dart';

import '../../domain/entities/task.dart';
import '../../domain/entities/task_filter.dart';

enum TaskListStatus { loading, success, failure }

class TaskListState extends Equatable {
  const TaskListState({
    this.status = TaskListStatus.loading,
    this.allTasks = const [],
    this.filter = const TaskFilter(),
    this.query = '',
    this.errorMessage,
  });

  final TaskListStatus status;
  final List<Task> allTasks;
  final TaskFilter filter;
  final String query;
  final String? errorMessage;

  // States are immutable, so the filtered list is computed once per instance
  // and reused across rebuilds.
  static final Expando<List<Task>> _visibleCache = Expando('visibleTasks');

  /// Tasks after search + filters, sorted by due date (earliest first).
  ///
  /// Search is word based: every word in the query must appear somewhere in
  /// the title or description, in any order ("milk buy" finds "Buy milk").
  List<Task> get visibleTasks => _visibleCache[this] ??= _computeVisible();

  List<Task> _computeVisible() {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    return allTasks.where((t) {
      if (!filter.matches(t)) return false;
      if (words.isEmpty) return true;
      final haystack = '${t.title} ${t.description}'.toLowerCase();
      return words.every(haystack.contains);
    }).toList()..sort((a, b) {
      final byDate = a.dueDate.compareTo(b.dueDate);
      return byDate != 0
          ? byDate
          : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  }

  /// Some changes are only saved on this device and still need to sync.
  bool get hasUnsyncedChanges => allTasks.any((t) => t.isPendingSync);

  int get pendingCount => allTasks.where((t) => !t.isCompleted).length;

  TaskListState copyWith({
    TaskListStatus? status,
    List<Task>? allTasks,
    TaskFilter? filter,
    String? query,
    String? errorMessage,
    bool clearError = false,
  }) {
    return TaskListState(
      status: status ?? this.status,
      allTasks: allTasks ?? this.allTasks,
      filter: filter ?? this.filter,
      query: query ?? this.query,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, allTasks, filter, query, errorMessage];
}

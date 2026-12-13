import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/task.dart';

class TaskModel extends Task {
  const TaskModel({
    required super.id,
    required super.title,
    required super.description,
    required super.dueDate,
    required super.priority,
    super.isCompleted,
    super.isPendingSync,
  });

  factory TaskModel.fromEntity(Task task) => TaskModel(
    id: task.id,
    title: task.title,
    description: task.description,
    dueDate: task.dueDate,
    priority: task.priority,
    isCompleted: task.isCompleted,
  );

  factory TaskModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final due = data['dueDate'];
    return TaskModel(
      id: doc.id,
      title: _string(data['title']),
      description: _string(data['description']),
      dueDate: due is Timestamp ? due.toDate() : missingDueDate,
      priority: TaskPriority.values.firstWhere(
        (p) => p.name == data['priority'],
        orElse: () => TaskPriority.medium,
      ),
      isCompleted: data['isCompleted'] == true,
      isPendingSync: doc.metadata.hasPendingWrites,
    );
  }

  /// Fixed stand-in for a document without a valid `dueDate`. A constant
  /// (rather than "now") keeps the task stable and makes it show up as long
  /// overdue, so the broken record is noticed instead of hidden as "today".
  static final DateTime missingDueDate = DateTime(1970);

  /// Firestore data is untrusted: never hard-cast, or one bad document would
  /// break the whole task stream.
  static String _string(Object? value) => value is String ? value : '';

  Map<String, dynamic> toMap() => {
    'title': title,
    'description': description,
    'dueDate': Timestamp.fromDate(dueDate),
    'priority': priority.name,
    'isCompleted': isCompleted,
  };
}

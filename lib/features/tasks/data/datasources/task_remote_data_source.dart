import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/task_model.dart';

abstract interface class TaskRemoteDataSource {
  Stream<List<TaskModel>> watchTasks(String userId);
  Future<void> addTask(String userId, TaskModel task);
  Future<void> updateTask(String userId, TaskModel task);
  Future<void> deleteTask(String userId, String taskId);
  Future<void> setCompleted(String userId, String taskId, bool isCompleted);
}

/// Tasks live at `users/{uid}/tasks/{taskId}`.
///
/// Firestore's offline persistence keeps a local cache, so reads and writes
/// keep working without a connection and sync later. A write's Future only
/// completes once the server acknowledges it, which never happens offline,
/// so [_queued] stops waiting after under a second and treats the write as
/// queued locally instead of leaving the UI spinning.
class TaskRemoteDataSourceImpl implements TaskRemoteDataSource {
  TaskRemoteDataSourceImpl(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _tasks(String userId) =>
      _firestore.collection('users').doc(userId).collection('tasks');

  @override
  Stream<List<TaskModel>> watchTasks(String userId) {
    return _tasks(userId)
        .orderBy('dueDate')
        // Metadata changes too, so a task's "pending" flag clears as soon
        // as the server confirms the write.
        .snapshots(includeMetadataChanges: true)
        .map((snap) => snap.docs.map(_parse).nonNulls.toList());
  }

  /// One unreadable document is skipped (and logged) instead of failing the
  /// whole snapshot and hiding every task.
  static TaskModel? _parse(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    try {
      return TaskModel.fromFirestore(doc);
    } catch (e) {
      debugPrint('Skipping unreadable task ${doc.id}: $e');
      return null;
    }
  }

  @override
  Future<void> addTask(String userId, TaskModel task) => _queued(
    _tasks(userId)
        .add({...task.toMap(), 'createdAt': FieldValue.serverTimestamp()}),
  );

  @override
  Future<void> updateTask(String userId, TaskModel task) => _queued(
    _tasks(userId).doc(task.id).set(task.toMap(), SetOptions(merge: true)),
  );

  @override
  Future<void> deleteTask(String userId, String taskId) =>
      _queued(_tasks(userId).doc(taskId).delete());

  @override
  Future<void> setCompleted(String userId, String taskId, bool isCompleted) =>
      _queued(_tasks(userId).doc(taskId).update({'isCompleted': isCompleted}));

  Future<void> _queued(Future<Object?> write) async {
    await write
        .then<void>((_) {})
        .timeout(const Duration(milliseconds: 800), onTimeout: () {});
  }
}

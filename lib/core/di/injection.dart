import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/tasks/data/datasources/task_remote_data_source.dart';
import '../../features/tasks/data/repositories/task_repository_impl.dart';
import '../../features/tasks/domain/repositories/task_repository.dart';
import '../../features/tasks/domain/usecases/task_usecases.dart';
import '../../features/tasks/presentation/bloc/task_list_bloc.dart';
import '../../features/tasks/presentation/cubit/task_form_cubit.dart';

/// Composition root: the one place where every layer gets wired together.
///
/// Fields are `late final`, so nothing touches Firebase until it is first
/// needed, which is always after `Firebase.initializeApp()` in `main()`.
class AppDependencies {
  // Data
  late final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  late final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final AuthRepository _authRepository = AuthRepositoryImpl(
    AuthRemoteDataSourceImpl(_firebaseAuth),
  );
  late final TaskRepository _taskRepository = TaskRepositoryImpl(
    TaskRemoteDataSourceImpl(_firestore),
  );

  AuthBloc createAuthBloc() => AuthBloc(
    watchAuthState: WatchAuthState(_authRepository),
    signIn: SignIn(_authRepository),
    signUp: SignUp(_authRepository),
    signOut: SignOut(_authRepository),
  );

  /// Task blocs depend on the signed-in user, so they are built per user.
  TaskListBloc createTaskListBloc(String userId) => TaskListBloc(
    userId: userId,
    watchTasks: WatchTasks(_taskRepository),
    toggleTaskStatus: ToggleTaskStatus(_taskRepository),
    deleteTask: DeleteTask(_taskRepository),
    updateTask: UpdateTask(_taskRepository),
  );

  TaskFormCubit createTaskFormCubit(String userId) => TaskFormCubit(
    userId: userId,
    addTask: AddTask(_taskRepository),
    updateTask: UpdateTask(_taskRepository),
  );
}

final AppDependencies deps = AppDependencies();

AuthBloc createAuthBloc() => deps.createAuthBloc();

TaskListBloc createTaskListBloc(String userId) =>
    deps.createTaskListBloc(userId);

TaskFormCubit createTaskFormCubit(String userId) =>
    deps.createTaskFormCubit(userId);

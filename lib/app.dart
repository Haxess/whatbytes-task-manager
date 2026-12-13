import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/pages/auth_flow.dart';
import 'features/tasks/presentation/bloc/task_list_bloc.dart';
import 'features/tasks/presentation/bloc/task_list_event.dart';
import 'features/tasks/presentation/pages/task_list_page.dart';

class TaskApp extends StatelessWidget {
  const TaskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AuthBloc>(
      create: (_) => createAuthBloc()..add(const AuthStarted()),
      child: MaterialApp(
        title: 'Gig Tasks',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const _AuthGate(),
      ),
    );
  }
}

/// Shows the right screen for the current auth state. Because it swaps the
/// whole subtree, logging in or out never leaves stale routes behind.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      buildWhen: (prev, curr) =>
          prev.status != curr.status || prev.user?.uid != curr.user?.uid,
      builder: (context, state) {
        switch (state.status) {
          case AuthStatus.unknown:
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          case AuthStatus.unauthenticated:
            return const AuthFlow();
          case AuthStatus.authenticated:
            final uid = state.user!.uid;
            return BlocProvider<TaskListBloc>(
              key: ValueKey(uid),
              create: (_) =>
                  createTaskListBloc(uid)
                    ..add(const TaskListSubscriptionRequested()),
              child: const TaskListPage(),
            );
        }
      },
    );
  }
}

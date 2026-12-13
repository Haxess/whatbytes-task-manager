import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/error/failures.dart';
import 'package:whatbytes/core/result.dart';
import 'package:whatbytes/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:whatbytes/features/auth/data/models/user_model.dart';
import 'package:whatbytes/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:whatbytes/features/auth/domain/entities/app_user.dart';
import 'package:whatbytes/features/auth/domain/usecases/auth_usecases.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_event.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_state.dart';
import 'package:whatbytes/features/tasks/data/datasources/task_remote_data_source.dart';
import 'package:whatbytes/features/tasks/data/models/task_model.dart';
import 'package:whatbytes/features/tasks/data/repositories/task_repository_impl.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/usecases/task_usecases.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_bloc.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_event.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_state.dart';
import 'package:whatbytes/features/tasks/presentation/cubit/task_form_cubit.dart';

class _RemoteTasks extends Mock implements TaskRemoteDataSource {}

class _RemoteAuth extends Mock implements AuthRemoteDataSource {}

class _WatchAuth extends Mock implements WatchAuthState {}

class _SignIn extends Mock implements SignIn {}

class _SignUp extends Mock implements SignUp {}

class _SignOut extends Mock implements SignOut {}

class _Watch extends Mock implements WatchTasks {}

class _Toggle extends Mock implements ToggleTaskStatus {}

class _Delete extends Mock implements DeleteTask {}

class _Update extends Mock implements UpdateTask {}

class _Add extends Mock implements AddTask {}

Task _t(String id, {DateTime? due, bool done = false}) => Task(
  id: id,
  title: 'T$id',
  description: '',
  dueDate: due ?? DateTime(2099, 1, 1),
  priority: TaskPriority.medium,
  isCompleted: done,
);

const _ok = Ok<void>(null);
final _day = DateTime(2026, 1, 1);

void main() {
  setUpAll(() {
    registerFallbackValue(_t('fallback'));
    registerFallbackValue(TaskModel.fromEntity(_t('fallback')));
  });

  group('TaskRepositoryImpl', () {
    late _RemoteTasks remote;
    late TaskRepositoryImpl repo;
    setUp(() {
      remote = _RemoteTasks();
      repo = TaskRepositoryImpl(remote);
    });

    Future<String?> msgFor(Object error) async {
      when(() => remote.addTask(any(), any())).thenThrow(error);
      final r = await repo.addTask('u', _t('1'));
      return r.fold((f) => f.message, (_) => null);
    }

    test('permission-denied -> permission message', () async {
      expect(
        await msgFor(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
        'You do not have permission to do that.',
      );
    });

    test('unavailable -> no internet message', () async {
      expect(
        await msgFor(
          FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
        ),
        'No internet connection.',
      );
    });

    test(
      'unknown Firebase code and non-Firebase errors -> generic message',
      () async {
        expect(
          await msgFor(
            FirebaseException(plugin: 'cloud_firestore', code: 'aborted'),
          ),
          'Something went wrong. Please try again.',
        );
        expect(
          await msgFor(StateError('boom')),
          'Something went wrong. Please try again.',
        );
      },
    );

    test('a failure never leaks the raw exception text to the user', () async {
      final m = await msgFor(Exception('secret-token-123 at /internal/path'));
      expect(m, isNot(contains('secret-token-123')));
    });

    test(
      'update / delete / setCompleted failures are all wrapped as Err',
      () async {
        when(() => remote.updateTask(any(), any())).thenThrow(StateError('x'));
        when(() => remote.deleteTask(any(), any())).thenThrow(StateError('x'));
        when(() => remote.setCompleted(any(), any(), any()))
            .thenThrow(StateError('x'));
        expect(await repo.updateTask('u', _t('1')), isA<Err<void>>());
        expect(await repo.deleteTask('u', '1'), isA<Err<void>>());
        expect(
          await repo.setCompleted('u', '1', isCompleted: true),
          isA<Err<void>>(),
        );
      },
    );

    test('async failures of the write future are also caught', () async {
      when(() => remote.deleteTask(any(), any()))
          .thenAnswer((_) => Future.error(StateError('late')));
      expect(await repo.deleteTask('u', '1'), isA<Err<void>>());
    });

    test(
      'watchTasks: values then a stream error -> Ok, Ok, Err, then done',
      () async {
        final ctrl = StreamController<List<TaskModel>>();
        when(() => remote.watchTasks(any())).thenAnswer((_) => ctrl.stream);
        final out = <Result<List<Task>>>[];
        final done = Completer<void>();
        repo.watchTasks('u').listen(out.add, onDone: done.complete);
        ctrl
          ..add([TaskModel.fromEntity(_t('1'))])
          ..add(const [])
          ..addError(
            FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
          );
        await done.future.timeout(const Duration(seconds: 2));
        expect(out.map((r) => r is Ok<List<Task>>), [true, true, false]);
      },
    );

    test('toggling a task writes the inverse of its current state', () async {
      when(() => remote.setCompleted(any(), any(), any()))
          .thenAnswer((_) async {});
      await ToggleTaskStatus(repo)('u', _t('1', done: true));
      verify(() => remote.setCompleted('u', '1', false)).called(1);
    });
  });

  group('AuthRepositoryImpl', () {
    late _RemoteAuth remote;
    late AuthRepositoryImpl repo;
    setUp(() {
      remote = _RemoteAuth();
      repo = AuthRepositoryImpl(remote);
    });

    Future<String> msgForCode(String code) async {
      when(() => remote.signIn(any(), any()))
          .thenThrow(FirebaseAuthException(code: code));
      final r = await repo.signIn(email: 'a@b.com', password: 'secret1');
      return r.fold((f) => f.message, (_) => 'OK');
    }

    const expected = {
      'invalid-credential': 'Email or password is incorrect.',
      'wrong-password': 'Email or password is incorrect.',
      'user-not-found': 'Email or password is incorrect.',
      'invalid-email': 'Please enter a valid email address.',
      'user-disabled': 'This account has been disabled.',
      'too-many-requests': 'Too many attempts. Try again in a few minutes.',
      'network-request-failed': 'No internet connection.',
      'some-new-code': 'Something went wrong. Please try again.',
    };
    expected.forEach((code, msg) {
      test('$code -> "$msg"', () async => expect(await msgForCode(code), msg));
    });

    test('email-already-in-use is reported on sign up', () async {
      when(() => remote.signUp(any(), any()))
          .thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      final r = await repo.signUp(email: 'a@b.com', password: 'secret1');
      expect(
        r.fold((f) => f.message, (_) => ''),
        'An account already exists with this email.',
      );
    });

    test(
      'a non-Firebase exception does not escape as a thrown error',
      () async {
        when(() => remote.signIn(any(), any())).thenThrow(StateError('x'));
        final r = await repo.signIn(email: 'a@b.com', password: 'secret1');
        expect(r, isA<Err<AppUser>>());
      },
    );

    test('signOut failure becomes an Err with a message', () async {
      when(() => remote.signOut()).thenThrow(StateError('x'));
      final r = await repo.signOut();
      expect(
        r.fold((f) => f.message, (_) => ''),
        'Could not log out. Please try again.',
      );
    });

    test('success returns the user', () async {
      when(() => remote.signIn(any(), any()))
          .thenAnswer((_) async => const UserModel(uid: 'u', email: 'a@b.com'));
      final r = await repo.signIn(email: 'a@b.com', password: 'secret1');
      expect(r.fold((_) => null, (u) => u.uid), 'u');
    });
  });

  group('AuthBloc', () {
    late _WatchAuth watch;
    late _SignIn signIn;
    late _SignUp signUp;
    late _SignOut signOut;
    setUp(() {
      watch = _WatchAuth();
      signIn = _SignIn();
      signUp = _SignUp();
      signOut = _SignOut();
      when(() => watch()).thenAnswer((_) => const Stream.empty());
    });
    AuthBloc build() => AuthBloc(
      watchAuthState: watch,
      signIn: signIn,
      signUp: signUp,
      signOut: signOut,
    );

    // ASSUMPTION: a second tap while a request is in flight must not fire a
    // second network call (double submit).
    test('double sign-in tap results in exactly one sign-in call', () async {
      final gate = Completer<Result<AppUser>>();
      when(
        () => signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) => gate.future);
      final bloc = build()
        ..add(const AuthSignInRequested(email: 'a@b.com', password: 'secret1'))
        ..add(const AuthSignInRequested(email: 'a@b.com', password: 'secret1'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(
        () => signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).called(1);
      gate.complete(const Ok(AppUser(uid: 'u', email: 'a@b.com')));
      await bloc.close();
    });

    test('double sign-up tap results in exactly one sign-up call', () async {
      final gate = Completer<Result<AppUser>>();
      when(
        () => signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) => gate.future);
      final bloc = build()
        ..add(const AuthSignUpRequested(email: 'a@b.com', password: 'secret1'))
        ..add(const AuthSignUpRequested(email: 'a@b.com', password: 'secret1'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      verify(
        () => signUp(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).called(1);
      gate.complete(const Ok(AppUser(uid: 'u', email: 'a@b.com')));
      await bloc.close();
    });

    // ASSUMPTION: if logout fails the user must be told; the repository
    // already produces "Could not log out" and the bloc should surface it.
    blocTest<AuthBloc, AuthState>(
      'failed sign-out surfaces the error message',
      setUp: () => when(() => signOut()).thenAnswer(
        (_) async => const Err<void>(AuthFailure('Could not log out.')),
      ),
      build: build,
      act: (b) => b.add(const AuthSignOutRequested()),
      wait: const Duration(milliseconds: 50),
      verify: (b) => expect(b.state.error, 'Could not log out.'),
    );

    blocTest<AuthBloc, AuthState>(
      'a new attempt clears the previous error',
      setUp: () {
        when(
          () => signIn(
            email: any(named: 'email'),
            password: any(named: 'password'),
          ),
        ).thenAnswer(
          (_) async => const Ok(AppUser(uid: 'u', email: 'a@b.com')),
        );
      },
      build: build,
      seed: () => const AuthState(error: 'old error'),
      act: (b) => b.add(
        const AuthSignInRequested(email: 'a@b.com', password: 'secret1'),
      ),
      verify: (b) => expect(b.state.error, isNull),
    );
  });

  group('TaskListBloc', () {
    late _Watch watch;
    late _Toggle toggle;
    late _Delete delete;
    late _Update update;
    late StreamController<Result<List<Task>>> ctrl;
    setUp(() {
      watch = _Watch();
      toggle = _Toggle();
      delete = _Delete();
      update = _Update();
      ctrl = StreamController<Result<List<Task>>>.broadcast();
      when(() => watch(any())).thenAnswer((_) => ctrl.stream);
    });
    tearDown(() {
      ctrl.close();
    });
    TaskListBloc build() => TaskListBloc(
      userId: 'u',
      watchTasks: watch,
      toggleTaskStatus: toggle,
      deleteTask: delete,
      updateTask: update,
    );

    Future<TaskListBloc> loaded(List<Task> tasks) async {
      final b = build()..add(const TaskListSubscriptionRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      ctrl.add(Ok(tasks));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      return b;
    }

    test('delete failure puts the task back and shows the error', () async {
      when(() => delete(any(), any())).thenAnswer(
        (_) async => const Err<void>(ServerFailure('No internet connection.')),
      );
      final b = await loaded([_t('1'), _t('2')]);
      b.add(TaskDeleted(_t('1')));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(b.state.allTasks.map((t) => t.id).toSet(), {'1', '2'});
      expect(b.state.errorMessage, 'No internet connection.');
      await b.close();
    });

    test(
      'delete failure does not duplicate a task the stream already restored',
      () async {
        final gate = Completer<Result<void>>();
        when(() => delete(any(), any())).thenAnswer((_) => gate.future);
        final b = await loaded([_t('1')]);
        b.add(TaskDeleted(_t('1')));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        ctrl.add(Ok([_t('1')])); // server snapshot arrives while delete pending
        await Future<void>.delayed(const Duration(milliseconds: 10));
        gate.complete(const Err<void>(ServerFailure('fail')));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(b.state.allTasks.where((t) => t.id == '1').length, 1);
        await b.close();
      },
    );

    test('toggle failure keeps the list and reports the error', () async {
      when(() => toggle(any(), any()))
          .thenAnswer((_) async => const Err<void>(ServerFailure('nope')));
      final b = await loaded([_t('1')]);
      b.add(TaskToggled(_t('1')));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(b.state.allTasks.length, 1);
      expect(b.state.errorMessage, 'nope');
      await b.close();
    });

    test(
      'stream failure -> failure status; a later good snapshot recovers',
      () async {
        final b = await loaded([_t('1')]);
        ctrl.add(const Err(ServerFailure('down')));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(b.state.status, TaskListStatus.failure);
        ctrl.add(Ok([_t('1'), _t('2')]));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(b.state.status, TaskListStatus.success);
        expect(b.state.errorMessage, isNull);
        expect(b.state.allTasks.length, 2);
        await b.close();
      },
    );

    test('closing the bloc cancels the Firestore subscription', () async {
      final b = await loaded([_t('1')]);
      expect(ctrl.hasListener, isTrue);
      await b.close();
      expect(ctrl.hasListener, isFalse);
    });

    test('deleting an id that is not in the list is harmless', () async {
      when(() => delete(any(), any())).thenAnswer((_) async => _ok);
      final b = await loaded([_t('1')]);
      b.add(TaskDeleted(_t('ghost')));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(b.state.allTasks.length, 1);
      await b.close();
    });

    test('undo (restore) failure is reported, not swallowed', () async {
      when(() => update(any(), any())).thenAnswer(
        (_) async => const Err<void>(ServerFailure('cannot restore')),
      );
      final b = await loaded([]);
      b.add(TaskRestored(_t('1')));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(b.state.errorMessage, 'cannot restore');
      await b.close();
    });
  });

  group('TaskFormCubit', () {
    late _Add add;
    late _Update update;
    setUp(() {
      add = _Add();
      update = _Update();
    });
    TaskFormCubit build() =>
        TaskFormCubit(userId: 'u', addTask: add, updateTask: update);

    Future<void> submit(
      TaskFormCubit c, {
      String title = 'a',
      Task? existing,
    }) => c.submit(
      existing: existing,
      title: title,
      description: '',
      dueDate: _day,
      priority: TaskPriority.low,
    );

    test(
      'title/description are trimmed; due time-of-day is preserved',
      () async {
        when(() => add(any(), any())).thenAnswer((_) async => _ok);
        await build().submit(
          title: '  Pay rent  ',
          description: '  now ',
          dueDate: DateTime(2026, 12, 14, 17, 30),
          priority: TaskPriority.high,
        );
        final t = verify(() => add('u', captureAny())).captured.single as Task;
        expect(t.title, 'Pay rent');
        expect(t.description, 'now');
        expect(t.dueDate, DateTime(2026, 12, 14, 17, 30));
      },
    );

    test(
      'editing keeps id and completed flag, and calls update not add',
      () async {
        when(() => update(any(), any())).thenAnswer((_) async => _ok);
        await submit(build(), title: 'x', existing: _t('42', done: true));
        final t =
            verify(() => update('u', captureAny())).captured.single as Task;
        expect(t.id, '42');
        expect(t.isCompleted, isTrue);
        verifyNever(() => add(any(), any()));
      },
    );

    test('failure emits failure with the message; retry can succeed', () async {
      var n = 0;
      when(() => add(any(), any())).thenAnswer(
        (_) async => n++ == 0 ? const Err<void>(ServerFailure('offline')) : _ok,
      );
      final c = build();
      await submit(c);
      expect(c.state.status, TaskFormStatus.failure);
      expect(c.state.errorMessage, 'offline');
      await submit(c);
      expect(c.state.status, TaskFormStatus.success);
    });

    // ASSUMPTION: double submit must create only one task.
    test('double submit while saving creates only one task', () async {
      final gate = Completer<Result<void>>();
      when(() => add(any(), any())).thenAnswer((_) => gate.future);
      final c = build();
      final a = submit(c);
      final b = submit(c);
      gate.complete(_ok);
      await Future.wait([a, b]);
      verify(() => add(any(), any())).called(1);
    });

    // ASSUMPTION: defence in depth - the cubit must not persist a blank
    // title even if the form validator is bypassed.
    test('whitespace-only title is not saved', () async {
      when(() => add(any(), any())).thenAnswer((_) async => _ok);
      await submit(build(), title: '   ');
      verifyNever(() => add(any(), any()));
    });
  });
}

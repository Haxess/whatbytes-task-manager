// QA round 2: fixes from round 1, the "saved on this device" sync notice,
// and the data layer's contract with the new Firestore rules.
// ignore_for_file: subtype_of_sealed_class

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/error/failures.dart';
import 'package:whatbytes/core/result.dart';
import 'package:whatbytes/core/theme/app_theme.dart';
import 'package:whatbytes/core/utils/validators.dart';
import 'package:whatbytes/features/auth/domain/entities/app_user.dart';
import 'package:whatbytes/features/auth/domain/usecases/auth_usecases.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_event.dart';
import 'package:whatbytes/features/tasks/data/datasources/task_remote_data_source.dart';
import 'package:whatbytes/features/tasks/data/models/task_model.dart';
import 'package:whatbytes/features/tasks/domain/entities/task.dart';
import 'package:whatbytes/features/tasks/domain/usecases/task_usecases.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_bloc.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_event.dart';
import 'package:whatbytes/features/tasks/presentation/bloc/task_list_state.dart';
import 'package:whatbytes/features/tasks/presentation/cubit/task_form_cubit.dart';
import 'package:whatbytes/features/tasks/presentation/pages/task_list_page.dart';

// ---- mocks -----------------------------------------------------------------

class _Firestore extends Mock implements FirebaseFirestore {}

class _Col extends Mock implements CollectionReference<Map<String, dynamic>> {}

class _DocRef extends Mock implements DocumentReference<Map<String, dynamic>> {}

class _Query extends Mock implements Query<Map<String, dynamic>> {}

class _QuerySnap extends Mock implements QuerySnapshot<Map<String, dynamic>> {}

class _QDoc extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class _Meta extends Mock implements SnapshotMetadata {}

class _WatchAuth extends Mock implements WatchAuthState {}

class _SignIn extends Mock implements SignIn {}

class _SignUp extends Mock implements SignUp {}

class _SignOut extends Mock implements SignOut {}

class _Watch extends Mock implements WatchTasks {}

class _Toggle extends Mock implements ToggleTaskStatus {}

class _Delete extends Mock implements DeleteTask {}

class _Update extends Mock implements UpdateTask {}

class _Add extends Mock implements AddTask {}

// ---- helpers ---------------------------------------------------------------

Task _t(String id, {bool pending = false, String title = 'Task'}) => Task(
  id: id,
  title: '$title $id',
  description: '',
  dueDate: DateTime(2099, 1, 1),
  priority: TaskPriority.medium,
  isPendingSync: pending,
);

const _ok = Ok<void>(null);
const _syncText = "Saved on this device. Will sync when you're online.";

_QDoc _qdoc(String id, {Map<String, dynamic>? data, bool throws = false}) {
  final meta = _Meta();
  when(() => meta.hasPendingWrites).thenReturn(false);
  final d = _QDoc();
  when(() => d.id).thenReturn(id);
  when(() => d.metadata).thenReturn(meta);
  if (throws) {
    when(d.data).thenThrow(StateError('corrupt'));
  } else {
    when(d.data).thenReturn(
      data ??
          {
            'title': 'T$id',
            'description': '',
            'dueDate': Timestamp.fromDate(DateTime(2099, 1, 1)),
            'priority': 'low',
            'isCompleted': false,
          },
    );
  }
  return d;
}

void main() {
  setUpAll(() {
    registerFallbackValue(_t('fallback'));
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(SetOptions(merge: true));
  });

  // ==========================================================================
  group('sync notice (state + bloc)', () {
    test('hasUnsyncedChanges is true only when some task is pending', () {
      TaskListState s(List<Task> t) =>
          TaskListState(status: TaskListStatus.success, allTasks: t);
      expect(s(const []).hasUnsyncedChanges, isFalse);
      expect(s([_t('1'), _t('2')]).hasUnsyncedChanges, isFalse);
      expect(s([_t('1'), _t('2', pending: true)]).hasUnsyncedChanges, isTrue);
    });

    test('a task that only changes pending -> synced is a different task', () {
      expect(_t('1', pending: true) == _t('1'), isFalse);
    });

    test('bloc reflects pending flag flipping without other changes', () async {
      final ctrl = StreamController<Result<List<Task>>>.broadcast();
      final watch = _Watch();
      when(() => watch(any())).thenAnswer((_) => ctrl.stream);
      final b = TaskListBloc(
        userId: 'u',
        watchTasks: watch,
        toggleTaskStatus: _Toggle(),
        deleteTask: _Delete(),
        updateTask: _Update(),
      )..add(const TaskListSubscriptionRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      ctrl.add(Ok([_t('1', pending: true)]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(b.state.hasUnsyncedChanges, isTrue);
      ctrl.add(Ok([_t('1')]));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(b.state.hasUnsyncedChanges, isFalse);
      await b.close();
      await ctrl.close();
    });
  });

  // ==========================================================================
  group('sync notice (TaskListPage widget)', () {
    late StreamController<Result<List<Task>>> ctrl;
    late TaskListBloc listBloc;
    late AuthBloc authBloc;

    setUp(() {
      ctrl = StreamController<Result<List<Task>>>.broadcast();
      final watch = _Watch();
      when(() => watch(any())).thenAnswer((_) => ctrl.stream);
      listBloc = TaskListBloc(
        userId: 'u',
        watchTasks: watch,
        toggleTaskStatus: _Toggle(),
        deleteTask: _Delete(),
        updateTask: _Update(),
      );
      final wa = _WatchAuth();
      when(() => wa()).thenAnswer((_) => const Stream.empty());
      authBloc = AuthBloc(
        watchAuthState: wa,
        signIn: _SignIn(),
        signUp: _SignUp(),
        signOut: _SignOut(),
      );
    });

    tearDown(() async {
      await listBloc.close();
      await authBloc.close();
      await ctrl.close();
    });

    // pumpAndSettle never settles while a progress indicator spins, so
    // advance a fixed amount of time instead.
    Future<void> settle(WidgetTester tester) async {
      // The bloc and stream were created in setUp, outside the test's fake
      // async zone, so let real async work run before pumping frames.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> pumpPage(WidgetTester tester, {double textScale = 1}) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: listBloc),
            BlocProvider.value(value: authBloc),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: const TaskListPage(),
          ),
        ),
      );
      // Subscribe before any data is pushed (broadcast streams drop events
      // sent before a listener exists).
      listBloc.add(const TaskListSubscriptionRequested());
      await settle(tester);
    }

    testWidgets('banner and per-task cloud icon appear while unsynced', (
      tester,
    ) async {
      await pumpPage(tester);
      ctrl.add(Ok([_t('1', pending: true), _t('2')]));
      await settle(tester);
      expect(find.text(_syncText), findsOneWidget);
      expect(
        find.byTooltip('Saved on this device, not synced yet'),
        findsOneWidget,
      );
    });

    testWidgets('banner disappears once the server confirms', (tester) async {
      await pumpPage(tester);
      ctrl.add(Ok([_t('1', pending: true)]));
      await settle(tester);
      expect(find.text(_syncText), findsOneWidget);
      ctrl.add(Ok([_t('1')]));
      await settle(tester);
      expect(find.text(_syncText), findsNothing);
      expect(
        find.byTooltip('Saved on this device, not synced yet'),
        findsNothing,
      );
    });

    testWidgets('no banner when everything is synced', (tester) async {
      await pumpPage(tester);
      ctrl.add(Ok([_t('1')]));
      await settle(tester);
      expect(find.text(_syncText), findsNothing);
    });

    testWidgets('banner on a 320x640 phone at 2x text does not overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 1920);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpPage(tester, textScale: 2);
      ctrl.add(Ok([_t('1', pending: true)]));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('banner shows even when a search hides the pending task', (
      tester,
    ) async {
      await pumpPage(tester);
      ctrl.add(Ok([_t('1', pending: true, title: 'Alpha'), _t('2')]));
      await settle(tester);
      listBloc.add(const TaskSearchChanged('zzz-no-match'));
      await settle(tester);
      expect(find.text(_syncText), findsOneWidget);
    });
  });

  // ==========================================================================
  group('TaskRemoteDataSourceImpl (mocked Firestore)', () {
    late _Firestore fs;
    late _Col tasksCol;
    late _Query query;
    late TaskRemoteDataSourceImpl ds;

    setUp(() {
      fs = _Firestore();
      final users = _Col();
      final userDoc = _DocRef();
      tasksCol = _Col();
      query = _Query();
      when(() => fs.collection('users')).thenReturn(users);
      when(() => users.doc(any())).thenReturn(userDoc);
      when(() => userDoc.collection('tasks')).thenReturn(tasksCol);
      when(() => tasksCol.orderBy('dueDate')).thenReturn(query);
      ds = TaskRemoteDataSourceImpl(fs);
    });

    test('one unreadable document is skipped, the rest still load', () async {
      final snap = _QuerySnap();
      final docs = [_qdoc('a'), _qdoc('bad', throws: true), _qdoc('c')];
      when(() => snap.docs).thenReturn(docs);
      when(
        () => query.snapshots(
          includeMetadataChanges: any(named: 'includeMetadataChanges'),
        ),
      ).thenAnswer((_) => Stream.value(snap));
      final tasks = await ds.watchTasks('u').first;
      expect(tasks.map((t) => t.id), ['a', 'c']);
    });

    test('listens with metadata changes so the pending flag can clear', () {
      when(
        () => query.snapshots(
          includeMetadataChanges: any(named: 'includeMetadataChanges'),
        ),
      ).thenAnswer((_) => const Stream.empty());
      ds.watchTasks('u');
      verify(() => query.snapshots(includeMetadataChanges: true)).called(1);
    });

    test('a write the server never acknowledges returns within ~1s', () async {
      when(() => tasksCol.add(any())).thenAnswer(
        (_) => Completer<DocumentReference<Map<String, dynamic>>>().future,
      );
      final sw = Stopwatch()..start();
      await ds.addTask('u', TaskModel.fromEntity(_t('1')));
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });

    test('an immediate server rejection is propagated, not swallowed', () {
      when(() => tasksCol.add(any())).thenAnswer(
        (_) => Future.error(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        ),
      );
      expect(
        ds.addTask('u', TaskModel.fromEntity(_t('1'))),
        throwsA(isA<FirebaseException>()),
      );
    });

    test('create payload matches the security rules key set', () async {
      when(() => tasksCol.add(any())).thenAnswer((_) async => _DocRef());
      await ds.addTask('u', TaskModel.fromEntity(_t('1')));
      final payload =
          verify(() => tasksCol.add(captureAny())).captured.single
              as Map<String, dynamic>;
      expect(payload.keys.toSet(), {
        'title',
        'description',
        'dueDate',
        'priority',
        'isCompleted',
        'createdAt',
      });
      expect(payload['dueDate'], isA<Timestamp>());
      expect(payload['priority'], isIn(['low', 'medium', 'high']));
    });

    test('update payload never touches createdAt (rules forbid it)', () async {
      final doc = _DocRef();
      when(() => tasksCol.doc('1')).thenReturn(doc);
      when(() => doc.set(any(), any())).thenAnswer((_) async {});
      await ds.updateTask('u', TaskModel.fromEntity(_t('1')));
      final payload =
          verify(() => doc.set(captureAny(), any())).captured.single
              as Map<String, dynamic>;
      expect(payload.containsKey('createdAt'), isFalse);
      expect(payload.containsKey('isPendingSync'), isFalse);
      expect(payload.containsKey('id'), isFalse);
    });
  });

  // ==========================================================================
  group('app limits match the Firestore rules', () {
    // ASSUMPTION: the app must not accept input the server rules will reject;
    // otherwise the write sits "pending", is rejected, and the task silently
    // vanishes. Rules: description <= 5000 chars, title <= 200 chars.
    test(
      'a description over 5000 characters is not sent to the server',
      () async {
        final add = _Add();
        when(() => add(any(), any())).thenAnswer((_) async => _ok);
        final c = TaskFormCubit(
          userId: 'u',
          addTask: add,
          updateTask: _Update(),
        );
        await c.submit(
          title: 'ok',
          description: 'x' * 5001,
          dueDate: DateTime(2099, 1, 1),
          priority: TaskPriority.low,
        );
        verifyNever(() => add(any(), any()));
        expect(c.state.status, TaskFormStatus.failure);
      },
    );

    test('a title over 200 characters is not sent to the server', () async {
      final add = _Add();
      when(() => add(any(), any())).thenAnswer((_) async => _ok);
      final c = TaskFormCubit(userId: 'u', addTask: add, updateTask: _Update());
      await c.submit(
        title: 'x' * 201,
        description: '',
        dueDate: DateTime(2099, 1, 1),
        priority: TaskPriority.low,
      );
      verifyNever(() => add(any(), any()));
    });
  });

  // ==========================================================================
  group('AuthBloc after round-1 fixes', () {
    late _WatchAuth watch;
    late StreamController<AppUser?> authStream;
    late _SignIn signIn;
    late _SignOut signOut;

    setUp(() {
      watch = _WatchAuth();
      authStream = StreamController<AppUser?>.broadcast();
      when(() => watch()).thenAnswer((_) => authStream.stream);
      signIn = _SignIn();
      signOut = _SignOut();
    });
    tearDown(() {
      authStream.close();
    });

    AuthBloc build() => AuthBloc(
      watchAuthState: watch,
      signIn: signIn,
      signUp: _SignUp(),
      signOut: signOut,
    );

    // ASSUMPTION: a "Could not log out" error must not follow the user onto
    // the login screen after a later logout succeeds.
    test('stale logout error is cleared once the user is signed out', () async {
      var calls = 0;
      when(() => signOut()).thenAnswer(
        (_) async => calls++ == 0
            ? const Err<void>(AuthFailure('Could not log out.'))
            : _ok,
      );
      final b = build()..add(const AuthStarted());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      authStream.add(const AppUser(uid: 'u', email: 'a@b.com'));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      b.add(const AuthSignOutRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(b.state.error, 'Could not log out.');
      b.add(const AuthSignOutRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      authStream.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(b.state.error, isNull);
      await b.close();
    });

    // ASSUMPTION: an unexpected exception must not leave the login button
    // permanently ignored by the new double-tap guard.
    test('sign-in that throws does not lock out later attempts', () async {
      var calls = 0;
      when(
        () => signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async {
        if (calls++ == 0) throw StateError('unexpected');
        return const Ok(AppUser(uid: 'u', email: 'a@b.com'));
      });
      final b = build();
      b.add(const AuthSignInRequested(email: 'a@b.com', password: 'secret1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      b.add(const AuthSignInRequested(email: 'a@b.com', password: 'secret1'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(calls, 2);
      expect(b.state.submitting, isFalse);
      await b.close();
    });
  });

  // ==========================================================================
  group('TaskFormCubit after round-1 fixes', () {
    TaskFormCubit build(_Add add) =>
        TaskFormCubit(userId: 'u', addTask: add, updateTask: _Update());

    Future<void> submit(TaskFormCubit c, {String title = 'a'}) => c.submit(
      title: title,
      description: '',
      dueDate: DateTime(2099, 1, 1),
      priority: TaskPriority.low,
    );

    test('blank title reports "Title is required."', () async {
      final c = build(_Add());
      await submit(c, title: ' \n\t ');
      expect(c.state.status, TaskFormStatus.failure);
      expect(c.state.errorMessage, 'Title is required.');
    });

    test('after a blank-title failure a valid submit goes through', () async {
      final add = _Add();
      when(() => add(any(), any())).thenAnswer((_) async => _ok);
      final c = build(add);
      await submit(c, title: '  ');
      await submit(c, title: 'Real');
      verify(() => add(any(), any())).called(1);
      expect(c.state.status, TaskFormStatus.success);
    });

    // ASSUMPTION: an unexpected exception must not leave the form stuck in
    // "saving" with the Save button disabled forever.
    test('an add that throws does not leave the form stuck saving', () async {
      var calls = 0;
      final add = _Add();
      when(() => add(any(), any())).thenAnswer((_) async {
        if (calls++ == 0) throw StateError('unexpected');
        return _ok;
      });
      final c = build(add);
      try {
        await submit(c);
      } catch (_) {
        // The exception itself is not the point; the state afterwards is.
      }
      expect(c.state.status, isNot(TaskFormStatus.submitting));
      await submit(c);
      expect(calls, 2);
    });
  });

  // ==========================================================================
  group('validators after the regex change', () {
    for (final good in [
      'first.last+tag@sub.example.co.uk',
      'UPPER@EXAMPLE.COM',
      'a@b.io',
      "o'neil@example.com",
      'user@xn--exmple-cua.com',
      'ünïcode@exämple.com',
      'a_b-c@my-domain.org',
    ]) {
      test('still accepts "$good"', () {
        expect(Validators.email(good), isNull);
      });
    }

    test('no catastrophic backtracking on a 100k-char hostile input', () {
      final hostile = 'a@${'b.' * 50000}!';
      final sw = Stopwatch()..start();
      Validators.email(hostile);
      Validators.email('${'a' * 100000}@b.com');
      expect(sw.elapsedMilliseconds, lessThan(200));
    });

    test('passwords with inner/edge spaces are allowed if not blank', () {
      expect(Validators.password(' abcde'), isNull);
      expect(Validators.password('pass word'), isNull);
    });
  });
}

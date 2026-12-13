import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:whatbytes/core/error/failures.dart';
import 'package:whatbytes/core/result.dart';
import 'package:whatbytes/features/auth/domain/entities/app_user.dart';
import 'package:whatbytes/features/auth/domain/usecases/auth_usecases.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_event.dart';
import 'package:whatbytes/features/auth/presentation/bloc/auth_state.dart';

class MockWatchAuthState extends Mock implements WatchAuthState {}

class MockSignIn extends Mock implements SignIn {}

class MockSignUp extends Mock implements SignUp {}

class MockSignOut extends Mock implements SignOut {}

void main() {
  late MockWatchAuthState watch;
  late MockSignIn signIn;
  late MockSignUp signUp;
  late MockSignOut signOut;
  late StreamController<AppUser?> authStream;

  const user = AppUser(uid: 'u1', email: 'a@b.com');

  setUp(() {
    watch = MockWatchAuthState();
    signIn = MockSignIn();
    signUp = MockSignUp();
    signOut = MockSignOut();
    authStream = StreamController<AppUser?>();
    when(() => watch()).thenAnswer((_) => authStream.stream);
  });

  tearDown(() {
    // Not awaited: close() never completes for a stream nobody listened to.
    authStream.close();
  });

  AuthBloc build() => AuthBloc(
    watchAuthState: watch,
    signIn: signIn,
    signUp: signUp,
    signOut: signOut,
  );

  blocTest<AuthBloc, AuthState>(
    'becomes authenticated when Firebase reports a user',
    build: build,
    act: (bloc) {
      bloc.add(const AuthStarted());
      authStream.add(user);
    },
    wait: const Duration(milliseconds: 20),
    expect: () => [
      const AuthState(status: AuthStatus.authenticated, user: user),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'becomes unauthenticated when there is no user',
    build: build,
    act: (bloc) {
      bloc.add(const AuthStarted());
      authStream.add(null);
    },
    wait: const Duration(milliseconds: 20),
    expect: () => [const AuthState(status: AuthStatus.unauthenticated)],
  );

  blocTest<AuthBloc, AuthState>(
    'wrong credentials show the error message and stop loading',
    setUp: () {
      when(() => signIn(email: 'a@b.com', password: 'wrong1')).thenAnswer(
        (_) async =>
            const Err<AppUser>(AuthFailure('Email or password is incorrect.')),
      );
    },
    build: build,
    act: (bloc) => bloc.add(
      const AuthSignInRequested(email: 'a@b.com', password: 'wrong1'),
    ),
    expect: () => [
      const AuthState(submitting: true),
      const AuthState(error: 'Email or password is incorrect.'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'duplicate email on sign up shows the error message',
    setUp: () {
      when(() => signUp(email: 'a@b.com', password: 'secret1')).thenAnswer(
        (_) async => const Err<AppUser>(
          AuthFailure('An account already exists with this email.'),
        ),
      );
    },
    build: build,
    act: (bloc) => bloc.add(
      const AuthSignUpRequested(email: 'a@b.com', password: 'secret1'),
    ),
    expect: () => [
      const AuthState(submitting: true),
      const AuthState(error: 'An account already exists with this email.'),
    ],
  );
}

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/app_user.dart';
import '../../domain/usecases/auth_usecases.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({
    required this._watchAuthState,
    required this._signIn,
    required this._signUp,
    required this._signOut,
  }) : super(const AuthState()) {
    on<AuthStarted>(_onStarted);
    on<AuthSignInRequested>(_onSignIn);
    on<AuthSignUpRequested>(_onSignUp);
    on<AuthSignOutRequested>(_onSignOut);
    on<AuthErrorDismissed>(
      (event, emit) => emit(state.copyWith(clearError: true)),
    );
  }

  final WatchAuthState _watchAuthState;
  final SignIn _signIn;
  final SignUp _signUp;
  final SignOut _signOut;

  /// Firebase is the single source of truth: login, sign up and logout all
  /// surface here through the auth-state stream.
  Future<void> _onStarted(AuthStarted event, Emitter<AuthState> emit) {
    return emit.forEach<AppUser?>(
      _watchAuthState(),
      onData: (user) => user == null
          ? state.copyWith(
              status: AuthStatus.unauthenticated,
              clearUser: true,
              submitting: false,
            )
          : state.copyWith(
              status: AuthStatus.authenticated,
              user: user,
              submitting: false,
              clearError: true,
            ),
    );
  }

  Future<void> _onSignIn(
    AuthSignInRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state.submitting) return; // ignore double taps while in flight
    emit(state.copyWith(submitting: true, clearError: true));
    final result = await _signIn(email: event.email, password: event.password);
    result.fold(
      (failure) =>
          emit(state.copyWith(submitting: false, error: failure.message)),
      (_) => emit(state.copyWith(submitting: false)),
    );
  }

  Future<void> _onSignUp(
    AuthSignUpRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state.submitting) return; // ignore double taps while in flight
    emit(state.copyWith(submitting: true, clearError: true));
    final result = await _signUp(email: event.email, password: event.password);
    result.fold(
      (failure) =>
          emit(state.copyWith(submitting: false, error: failure.message)),
      (_) => emit(state.copyWith(submitting: false)),
    );
  }

  Future<void> _onSignOut(
    AuthSignOutRequested event,
    Emitter<AuthState> emit,
  ) async {
    final result = await _signOut();
    result.fold(
      (failure) => emit(state.copyWith(error: failure.message)),
      (_) {},
    );
  }
}

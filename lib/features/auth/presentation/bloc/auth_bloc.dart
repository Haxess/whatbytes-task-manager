import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/result.dart';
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
              clearError: true,
            )
          : state.copyWith(
              status: AuthStatus.authenticated,
              user: user,
              submitting: false,
              clearError: true,
            ),
    );
  }

  Future<void> _onSignIn(AuthSignInRequested event, Emitter<AuthState> emit) =>
      _submit(
        emit,
        () => _signIn(email: event.email, password: event.password),
      );

  Future<void> _onSignUp(AuthSignUpRequested event, Emitter<AuthState> emit) =>
      _submit(
        emit,
        () => _signUp(email: event.email, password: event.password),
      );

  /// Runs one sign-in/sign-up request. Double taps are ignored while one is
  /// in flight, and `submitting` is always reset, even if something throws,
  /// so the button can never get stuck.
  Future<void> _submit(
    Emitter<AuthState> emit,
    Future<Result<AppUser>> Function() request,
  ) async {
    if (state.submitting) return;
    emit(state.copyWith(submitting: true, clearError: true));
    try {
      final result = await request();
      result.fold(
        (failure) =>
            emit(state.copyWith(submitting: false, error: failure.message)),
        (_) => emit(state.copyWith(submitting: false)),
      );
    } catch (_) {
      emit(
        state.copyWith(
          submitting: false,
          error: 'Something went wrong. Please try again.',
        ),
      );
    }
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

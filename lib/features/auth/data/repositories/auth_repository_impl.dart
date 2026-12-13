import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/result.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._remote);

  final AuthRemoteDataSource _remote;

  @override
  Stream<AppUser?> get authStateChanges => _remote.authStateChanges;

  @override
  Future<Result<AppUser>> signIn({
    required String email,
    required String password,
  }) => _guard(() => _remote.signIn(email, password));

  @override
  Future<Result<AppUser>> signUp({
    required String email,
    required String password,
  }) => _guard(() => _remote.signUp(email, password));

  @override
  Future<Result<void>> signOut() async {
    try {
      await _remote.signOut();
      return const Ok<void>(null);
    } catch (_) {
      return const Err<void>(
        AuthFailure('Could not log out. Please try again.'),
      );
    }
  }

  Future<Result<AppUser>> _guard(Future<AppUser> Function() action) async {
    try {
      return Ok(await action());
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuthException: ${e.code} - ${e.message}');
      return Err(AuthFailure(_messageFor(e.code)));
    } catch (e) {
      debugPrint('Auth error: $e');
      return const Err(AuthFailure('Something went wrong. Please try again.'));
    }
  }

  /// Turns Firebase error codes into text a human can act on.
  static String _messageFor(String code) {
    switch (code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is incorrect.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'email-already-in-use':
        return 'An account already exists with this email.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Try again in a few minutes.';
      case 'network-request-failed':
        return 'No internet connection.';
      case 'operation-not-allowed':
      case 'configuration-not-found':
        return 'Email sign-in is not enabled for this app yet.';
      case 'app-not-authorized':
      case 'invalid-api-key':
        return 'This app is not set up correctly with Firebase.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}

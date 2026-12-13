import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

abstract interface class AuthRemoteDataSource {
  Stream<UserModel?> get authStateChanges;
  Future<UserModel> signIn(String email, String password);
  Future<UserModel> signUp(String email, String password);
  Future<void> signOut();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  AuthRemoteDataSourceImpl(this._auth);

  final FirebaseAuth _auth;

  @override
  Stream<UserModel?> get authStateChanges => _auth.authStateChanges().map(
    (user) => user == null ? null : UserModel.fromFirebase(user),
  );

  @override
  Future<UserModel> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toModel(cred);
  }

  @override
  Future<UserModel> signUp(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _toModel(cred);
  }

  @override
  Future<void> signOut() => _auth.signOut();

  UserModel _toModel(UserCredential cred) {
    final user = cred.user;
    if (user == null) {
      throw FirebaseAuthException(code: 'unknown');
    }
    return UserModel.fromFirebase(user);
  }
}

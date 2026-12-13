import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/entities/app_user.dart';

class UserModel extends AppUser {
  const UserModel({required super.uid, required super.email});

  factory UserModel.fromFirebase(User user) =>
      UserModel(uid: user.uid, email: user.email ?? '');
}

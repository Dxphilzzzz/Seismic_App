import 'package:firebase_auth/firebase_auth.dart';

import '../core/firebase/firebase_configuration.dart';

class AdminAuthService {
  /// Short usernames, the same as on the web app (useAuth.ts). NEVER put a
  /// password here: Firebase checks it.
  static const _usernames = {'sim': FirebaseConfiguration.defaultAdminEmail};

  /// "SIM" (any case) or a full email address → the Firebase email, else null.
  static String? emailFor(String login) {
    final name = login.trim();
    return name.contains('@') ? name : _usernames[name.toLowerCase()];
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> signIn({required String login, required String password}) async {
    final email = emailFor(login);
    if (email == null) throw const WrongLoginException();
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('Firebase did not return a signed-in user.');
    }

    await verifyCurrentAdmin();
  }

  Future<void> verifyCurrentAdmin() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AdminAccessDeniedException();
    }

    final token = await user.getIdTokenResult(true);
    if (token.claims?['admin'] != true) {
      await _auth.signOut();
      throw const AdminAccessDeniedException();
    }
  }

  Future<void> signOut() => _auth.signOut();
}

class WrongLoginException implements Exception {
  const WrongLoginException();

  @override
  String toString() => 'Wrong username or password.';
}

class AdminAccessDeniedException implements Exception {
  const AdminAccessDeniedException();

  @override
  String toString() => 'This account does not have administrator access.';
}

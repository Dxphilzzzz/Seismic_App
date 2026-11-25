import 'package:firebase_auth/firebase_auth.dart';

class AdminAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> signIn({required String email, required String password}) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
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

class AdminAccessDeniedException implements Exception {
  const AdminAccessDeniedException();

  @override
  String toString() => 'This account does not have administrator access.';
}

import 'package:firebase_auth/firebase_auth.dart';

class AuthViewModel {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  Future<UserCredential> loginUser(
      String email,
      String password,
      ) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }
  Future<UserCredential> registerUser(
      String email,
      String password,
      ) async {
    try{
      return await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    }
    catch(e) {
      rethrow;
    }
    }
  Future<void> sendPasswordResetEmail(
      String email,
      ) async {
    try{
      return await _auth.sendPasswordResetEmail(
        email: email
      );
    }
    catch(e) {
      rethrow;
    }

  }
  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;
  
}

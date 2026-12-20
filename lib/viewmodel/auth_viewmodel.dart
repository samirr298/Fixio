import 'package:firebase_auth/firebase_auth.dart';
import 'package:fixio/repository/user_repository_impl.dart';
import 'package:fixio/services/firestore_service.dart';

import '../model/user_model.dart';
import '../repository/user_repository.dart';

class AuthViewModel {
  final FirebaseAuth _auth;
  final UserRepository _userRepository;

  AuthViewModel({FirebaseAuth? auth, UserRepository? userRepository})
    : _auth = auth ?? FirebaseAuth.instance,
      _userRepository =
          userRepository ?? UserRepositoryImpl(FirestoreService());

  Future<UserCredential> loginUser(String email, String password) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<UserCredential> registerUser(String email, String password) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      return await _auth.sendPasswordResetEmail(email: email);
    } catch (e) {
      rethrow;
    }
  }

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> logoutUser() async {
    return await _auth.signOut();
  }

  Future<void> registerUserWithProfile({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String role,
  }) async {
    final credential = await registerUser(email, password);
    final uid = credential.user!.uid;

    final user = UserModel(
      uid: uid,
      fullName: name,
      email: email,
      phone: phone,
      role: role,
    );

    await _userRepository.saveUser(user);
  }

  DateTime? get accountCreationDate {
    final user = currentUser;
    if (user == null) {
      return null;
    }
    return user.metadata.creationTime;
  }

  Future<void> updateProfile({
    required String fullName,
    required String phone,
  }) async {
    final user = _auth.currentUser;

    if (user != null) {
      await _userRepository.updateUserData(
        uid: user.uid,
        fullName: fullName,
        phone: phone,
      );
    } else {
      throw Exception('No authenticated user found.');
    }
  }

  Future<void> updateCustomerSettings({
    String? address,
    bool? pushNotificationsEnabled,
    bool? smsNotificationsEnabled,
    String? preferredLanguage,
  }) async {
    final user = currentUser;
    if (user == null) {
      throw StateError('No authenticated user found.');
    }

    await _userRepository.updateCustomerSettings(
      uid: user.uid,
      address: address,
      pushNotificationsEnabled: pushNotificationsEnabled,
      smsNotificationsEnabled: smsNotificationsEnabled,
      preferredLanguage: preferredLanguage,
    );
  }

  Future<UserModel?> getUserProfile(String uid) {
    return _userRepository.getUser(uid);
  }

  Stream<UserModel?> watchUserProfile(String uid) {
    return _userRepository.watchUser(uid);
  }
}

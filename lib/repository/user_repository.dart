import '../model/user_model.dart';
import '../services/firestore_service.dart';

class UserRepository {
  final FirestoreService _firestoreService = FirestoreService();

  Future<void> saveUser(UserModel user) async {
    await _firestoreService.saveUserData(user);
  }

  Future<UserModel?> getUser(String uid) async {
    return await _firestoreService.getUserData(uid: uid);
  }
  Future<void> updateUserData({
    required String uid,
    required String fullName,
    required String phone,

  }) async {
    await _firestoreService.updateUserData(uid: uid, fullName: fullName, phone: phone);
  }
}
import '../model/user_model.dart';
import '../services/firestore_service.dart';
import '../repository/user_repository.dart';

class UserRepositoryImpl implements UserRepository {
  final FirestoreService _firestoreService;

  UserRepositoryImpl(this._firestoreService);

  @override
  Future<void> saveUser(UserModel user) async {
    await _firestoreService.saveUserData(user);
  }

  @override
  Future<UserModel?> getUser(String uid) async {
    return await _firestoreService.getUserData(uid: uid);
  }

  @override
  Stream<UserModel?> watchUser(String uid) {
    return _firestoreService.watchUserData(uid: uid);
  }

  @override
  Future<void> updateUserData({
    required String uid,
    required String fullName,
    required String phone,
  }) async {
    await _firestoreService.updateUserData(
      uid: uid,
      fullName: fullName,
      phone: phone,
    );
  }

  @override
  Future<void> updateCustomerSettings({
    required String uid,
    String? address,
    bool? pushNotificationsEnabled,
    bool? smsNotificationsEnabled,
    String? preferredLanguage,
  }) {
    return _firestoreService.updateCustomerSettings(
      uid: uid,
      address: address,
      pushNotificationsEnabled: pushNotificationsEnabled,
      smsNotificationsEnabled: smsNotificationsEnabled,
      preferredLanguage: preferredLanguage,
    );
  }
}

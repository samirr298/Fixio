import '../model/user_model.dart';

abstract class UserRepository {
  Future<void> saveUser(UserModel user);
  Future<UserModel?> getUser(String uid);
  Stream<UserModel?> watchUser(String uid);
  Future<void> updateUserData({
    required String uid,
    required String fullName,
    required String phone,
  });
  Future<void> updateCustomerSettings({
    required String uid,
    String? address,
    bool? pushNotificationsEnabled,
    bool? smsNotificationsEnabled,
    String? preferredLanguage,
  });
}

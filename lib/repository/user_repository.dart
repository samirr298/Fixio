import '../model/user_model.dart';

abstract class UserRepository {
  Future<void> saveUser(UserModel user);
  Future<UserModel?> getUser(String uid);
  Future<void> updateUserData({
    required String uid,
    required String fullName,
    required String phone,
  });
}

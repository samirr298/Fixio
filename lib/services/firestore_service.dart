
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../model/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Save user profile
  Future<void> saveUserData(UserModel user) async {
    await _firestore
        .collection('users')
        .doc(user.uid)
        .set(user.toMap());
  }

  // Fetch user profile once
  Future<UserModel?> getUserData({
    required String uid,
  }) async {
    try {
      debugPrint('Fetching profile for UID: $uid');

      final userData = await _firestore
          .collection('users')
          .doc(uid)
          .get();

      debugPrint('Document exists: ${userData.exists}');
      debugPrint('Document data: ${userData.data()}');

      if (userData.exists) {
        return UserModel.fromMap({
          ...userData.data()!,
          'uid': userData.id,
        });
      }

      return null;
    } catch (e) {
      debugPrint('FIRESTORE FETCH ERROR: $e');
      rethrow;
    }
  }

  // Listen continuously for profile changes
  Stream<UserModel?> watchUserData({required String uid}) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((document) {
      if (document.exists) {
        return UserModel.fromMap({
          ...document.data()!,
          'uid': document.id,
        });
      }

      return null;
    });
  }
  Future<void> updateUserData({
    required String uid,
    required String fullName,

    required String phone,

  }) async {
    await _firestore.collection('user').doc(uid).update({
      'fullName': fullName,
      'phone': phone,
    });

  }
}

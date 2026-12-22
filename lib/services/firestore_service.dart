import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../model/user_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore;
  final String? Function() _currentUserId;

  FirestoreService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    String? Function()? currentUserId,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUserId =
           currentUserId ??
           (() => (auth ?? FirebaseAuth.instance).currentUser?.uid);

  void _requireAuthenticatedOwner(String uid) {
    final currentId = _currentUserId();
    if (currentId != null && currentId.isNotEmpty && currentId != uid) {
      throw StateError('User profile access requires the authenticated user.');
    }
  }

  // Save user profile
  Future<void> saveUserData(UserModel user) async {
    _requireAuthenticatedOwner(user.uid);
    await _firestore.collection('users').doc(user.uid).set(user.toMap());
  }

  // Fetch user profile once
  Future<UserModel?> getUserData({required String uid}) async {
    _requireAuthenticatedOwner(uid);
    try {
      final userData = await _firestore.collection('users').doc(uid).get();

      if (userData.exists) {
        return UserModel.fromMap({...userData.data()!, 'uid': userData.id});
      }

      return null;
    } catch (e) {
      debugPrint('FIRESTORE FETCH ERROR: $e');
      rethrow;
    }
  }

  // Listen continuously for profile changes
  Stream<UserModel?> watchUserData({required String uid}) {
    _requireAuthenticatedOwner(uid);
    return _firestore.collection('users').doc(uid).snapshots().map((document) {
      if (document.exists) {
        return UserModel.fromMap({...document.data()!, 'uid': document.id});
      }

      return null;
    });
  }




  Future<void> updateUserData({
    required String uid,
    required String fullName,
    required String phone,
  }) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;

      debugPrint('========== PROFILE DEBUG ==========');
      debugPrint('AUTH UID: ${currentUser?.uid}');
      debugPrint('PASSED UID: $uid');
      debugPrint('AUTH EMAIL: ${currentUser?.email}');

      if (currentUser == null) {
        throw StateError('No authenticated Firebase user.');
      }

      if (currentUser.uid != uid) {
        throw StateError('Authenticated UID does not match passed UID.');
      }

      final docRef = _firestore.collection('users').doc(uid);

      debugPrint('DOCUMENT PATH: users/$uid');

      final docSnap = await docRef.get();

      debugPrint('DOCUMENT EXISTS: ${docSnap.exists}');
      debugPrint('DOCUMENT DATA: ${docSnap.data()}');

      if (!docSnap.exists) {
        throw StateError('User document does not exist.');
      }

      final data = docSnap.data()!;

      debugPrint('DOCUMENT UID: ${data['uid']}');
      debugPrint('DOCUMENT EMAIL: ${data['email']}');
      debugPrint('DOCUMENT ROLE: ${data['role']}');

      await docRef.update({
        'fullName': fullName.trim(),
        'phone': phone.trim(),
      });

      debugPrint('PROFILE UPDATE SUCCESS');
      debugPrint('NEW NAME: ${fullName.trim()}');

    } catch (e, stackTrace) {
      debugPrint('========== PROFILE UPDATE FAILED ==========');
      debugPrint('ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');
      rethrow;
    }
  }



  Future<void> updateCustomerSettings({
    required String uid,
    String? address,
    bool? pushNotificationsEnabled,
    bool? smsNotificationsEnabled,
    String? preferredLanguage,
  }) async {
    _requireAuthenticatedOwner(uid);
    final updates = <String, dynamic>{};
    if (address != null) updates['address'] = address.trim();
    if (pushNotificationsEnabled != null) {
      updates['pushNotificationsEnabled'] = pushNotificationsEnabled;
    }
    if (smsNotificationsEnabled != null) {
      updates['smsNotificationsEnabled'] = smsNotificationsEnabled;
    }
    if (preferredLanguage != null) {
      if (preferredLanguage.trim().isEmpty) {
        throw ArgumentError.value(
          preferredLanguage,
          'preferredLanguage',
          'Language cannot be empty',
        );
      }
      updates['preferredLanguage'] = preferredLanguage.trim();
    }
    if (uid.trim().isEmpty || updates.isEmpty) {
      throw ArgumentError('A user ID and at least one setting are required.');
    }

    await _firestore.collection('users').doc(uid).update(updates);
  }
}

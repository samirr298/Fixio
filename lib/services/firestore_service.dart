import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> saveUserData(
      String uid,
      String name,
      String email,
      String phone,
      String role,
      ) async {
    await _firestore.collection('users').doc(uid).set({
      'fullName': name,
      'email': email,
      'phone': phone,
      'role': role,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
  Future<Map<String, dynamic>?> getUserData({required String uid}) async {
    final userData = await _firestore.collection('users').doc(uid).get();
    if (userData.exists) {
      return userData.data();
    }
    return null;
  }
}
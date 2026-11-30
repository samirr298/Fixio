import 'package:firebase_auth/firebase_auth.dart';
import 'package:fixio/services/firestore_service.dart';
import 'package:fixio/view/authentication/login_screen.dart';
import 'package:fixio/viewmodel/auth_viewmodel.dart';
import 'package:flutter/material.dart';
import '../dashboard/dashboard_screen.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authViewModel = AuthViewModel();
    final firestoreService = FirestoreService();

    return StreamBuilder<User?>(
      stream: authViewModel.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = snapshot.data;
        if (user == null) {
          return const LoginScreen();
        }

        return FutureBuilder<Map<String, dynamic>?>(
        future: firestoreService.getUserData(uid: user.uid),
        builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
        );
        }

        final role = userSnapshot.data?['role'];
        return const Scaffold(
        body: DashboardScreen(),
        );
        },
        );
      },
    );
  }
}
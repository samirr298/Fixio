import 'package:firebase_auth/firebase_auth.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/model/user_model.dart';
import 'package:fixio/view/authentication/login_screen.dart';
import 'package:fixio/view/technician/technician_dashboard_screen.dart';
import 'package:fixio/view/technician/technician_registration_screen.dart';
import 'package:fixio/viewmodel/auth_viewmodel.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dashboard/dashboard_screen.dart';
import '../../main.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.read<AuthViewModel>();
    final technicianViewModel = context.read<TechnicianViewModel>();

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

        return FutureBuilder<UserModel?>(
          future: authViewModel.getUserProfile(user.uid),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            if (userSnapshot.hasError) {
              debugPrint('PROFILE ERROR: ${userSnapshot.error}');
              return const Scaffold(
                body: Center(child: Text('Failed to load user profile')),
              );
            }

            final userProfile = userSnapshot.data;

            if (userProfile != null &&
                fixioPushInitializedUsers.add(userProfile.uid)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                fixioPushNotifications.initialize(
                  enabled: userProfile.pushNotificationsEnabled ?? true,
                );
              });
            }

            if (userProfile == null) {
              return Scaffold(
                body: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('User profile not found'),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () async {
                          await authViewModel.logoutUser();
                        },
                        child: const Text('Logout'),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (userProfile.isTechnician) {
              return FutureBuilder<Technician?>(
                future: technicianViewModel.getTechnicianProfile(user.uid),
                builder: (context, techSnapshot) {
                  if (techSnapshot.connectionState == ConnectionState.waiting) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (techSnapshot.hasError) {
                    debugPrint(
                      'TECHNICIAN PROFILE ERROR: ${techSnapshot.error}',
                    );
                    return const Scaffold(
                      body: Center(
                        child: Text('Failed to load technician profile'),
                      ),
                    );
                  }

                  final techProfile = techSnapshot.data;

                  // If technician onboarding profile is missing, direct to registration/onboarding
                  if (techProfile == null) {
                    return const TechnicianRegistrationScreen();
                  }

                  return TechnicianDashboardScreen(user: userProfile);
                },
              );
            }

            if (userProfile.isCustomer) {
              return CustomerDashboardScreen(user: userProfile);
            }

            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.manage_accounts_outlined, size: 44),
                      const SizedBox(height: 16),
                      const Text(
                        'This account does not have a supported Fixio role.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: authViewModel.logoutUser,
                        child: const Text('Log out'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

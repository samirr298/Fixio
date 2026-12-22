import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../emergency/emergency_eta_estimate.dart';

class NotificationCentreScreen extends StatelessWidget {
  const NotificationCentreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: uid == null
          ? const Center(child: Text('Sign in to view notifications.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('notifications')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Unable to load notifications.'),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.data?.docs.isEmpty ?? true) {
                  return const Center(child: Text('No notifications yet.'));
                }
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: snapshot.data!.docs.map((document) {
                    final data = document.data();
                    final requestId =
                        data['emergencyRequestId'] as String?;
                    return Card(
                      child: ListTile(
                        title: Text(data['title'] as String? ?? 'Notification'),
                        subtitle:
                            Text(data['message'] as String? ?? ''),
                        trailing: data['read'] == false
                            ? const Icon(Icons.fiber_manual_record,
                                color: Colors.blue)
                            : null,
                        onTap: () async {
                          await document.reference.update({'read': true});
                          if (requestId != null &&
                              requestId.isNotEmpty &&
                              context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => EmergencyEtaEstimateScreen(
                                  requestId: requestId,
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    );
                  }).toList(),
                );
              },
            ),
    );
  }
}

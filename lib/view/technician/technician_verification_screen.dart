import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/technician_model.dart';
import '../../viewmodel/technician_viewmodel.dart';

class TechnicianVerificationScreen extends StatelessWidget {
  const TechnicianVerificationScreen({super.key, this.technicianId});

  final String? technicianId;

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final uid = currentUid;
    return Scaffold(
      appBar: AppBar(title: const Text('Verification')),
      body: uid == null || (technicianId != null && technicianId != uid)
          ? const Center(
              child: Text(
                'Verification is only available to the signed-in technician.',
              ),
            )
          : StreamBuilder<Technician?>(
              stream: context
                  .read<TechnicianViewModel>()
                  .watchTechnicianProfile(uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Verification status is unavailable. Check your connection and try again.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final technician = snapshot.data;
                if (technician == null) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'A professional profile is required before verification status can be shown.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final verified = technician.isVerified;
                return ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              verified
                                  ? Icons.verified_user_rounded
                                  : Icons.pending_actions_rounded,
                              color: verified
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD97706),
                              size: 36,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              technician.verificationSummary,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              verified
                                  ? 'Your technician profile is marked as verified.'
                                  : 'This status reflects the current technician profile data.',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Document submission is not available in the app yet. No identity documents or credentials have been collected or submitted.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Verification'),
                          content: const Text(
                            'Verification status is read from your existing technician profile. Document upload and submission will be added when a secure review workflow is available.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.help_outline),
                      label: const Text('About verification'),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

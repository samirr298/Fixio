
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/user_model.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../favourites/favourite_technicians_screen.dart';
import '../booking/booking_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserModel user;

  const ProfileScreen({
    super.key,
    required this.user,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color blue = Color(0xFF2563EB);
  static const Color borderColor = Color(0xFFD8E1F0);
  static const Color muted = Color(0xFF64748B);

  late String userName = widget.user.fullName;
  late String email = widget.user.email;
  late String phone = widget.user.phone;

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.user.fullName != widget.user.fullName) {
      userName = widget.user.fullName;
    }

    if (oldWidget.user.phone != widget.user.phone) {
      phone = widget.user.phone;
    }

    if (oldWidget.user.email != widget.user.email) {
      email = widget.user.email;
    }
  }

  @override
  Widget build(BuildContext context) {
    final authViewModel = context.read<AuthViewModel>();
    final accountCreationDate = authViewModel.accountCreationDate;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              profileCard(accountCreationDate),
              const SizedBox(height: 14),

              sectionTitle('ACCOUNT & LOCATIONS'),
              sectionCard([
                settingsTile(
                  icon: Icons.history_rounded,
                  title: 'Booking History & Receipts',
                  subtitle: 'Review past and upcoming maintenance services',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                        const BookingHistoryScreen(),
                      ),
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.favorite_border_rounded,
                  title: 'Saved Favourite Technicians',
                  subtitle: 'Find & re-book trusted service providers',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                        const FavouriteTechniciansScreen(),
                      ),
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.location_on_outlined,
                  title: 'Saved Addresses',
                  subtitle: 'Downtown Apt, 4B, Kathmandu',
                  onTap: () {
                    showInfoDialog(
                      'Saved Addresses',
                      'Downtown Apt, 4B, Kathmandu',
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.contact_phone_outlined,
                  title: 'Emergency Contacts',
                  subtitle: '1 registered',
                  showDivider: false,
                  onTap: () {
                    showInfoDialog(
                      'Emergency Contacts',
                      'Your emergency contact is registered.',
                    );
                  },
                ),
              ]),

              const SizedBox(height: 20),

              sectionTitle('PREFERENCES'),
              sectionCard([
                settingsTile(
                  icon: Icons.notifications_none,
                  title: 'Notification Preferences',
                  subtitle: 'Push, SMS',
                  onTap: showNotificationDialog,
                ),
                settingsTile(
                  icon: Icons.translate,
                  title: 'Language',
                  subtitle: 'English',
                  showDivider: false,
                  onTap: showLanguageDialog,
                ),
              ]),

              const SizedBox(height: 20),

              sectionTitle('SUPPORT & LEGAL'),
              sectionCard([
                settingsTile(
                  icon: Icons.support_agent,
                  title: 'Help Center & Support',
                  subtitle: '24/7 dedicated dispatch team',
                  onTap: () {
                    showInfoDialog(
                      'Help Center & Support',
                      'Contact the Fixio support team for assistance.',
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.gavel_outlined,
                  title: 'Fixio Service Terms & Privacy',
                  subtitle: 'Version 2.4.1',
                  showDivider: false,
                  onTap: () {
                    showInfoDialog(
                      'Terms & Privacy',
                      'Fixio Service Terms & Privacy - Version 2.4.1',
                    );
                  },
                ),
              ]),

              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: showLogoutDialog,
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Log Out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              const Center(
                child: Text(
                  'Fixio Mobile Service Client v2.4.1 (Build 118)',
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // PROFILE CARD

  Widget profileCard(DateTime? accountCreationDate) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: cardDecoration(),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFD6E4FF),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  userName.isNotEmpty
                      ? userName.trim()[0].toUpperCase()
                      : '?',
                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 11,
                        color: muted,
                      ),
                    ),
                    Text(
                      phone,
                      style: const TextStyle(
                        fontSize: 11,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 6),

              OutlinedButton(
                onPressed: showEditProfileDialog,
                style: OutlinedButton.styleFrom(
                  foregroundColor: blue,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: const BorderSide(color: borderColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Edit Profile',
                  style: TextStyle(fontSize: 10),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              _buildRoleBadge(),

              const SizedBox(width: 8),

              Expanded(
                child: Text(
                  accountCreationDate != null
                      ? 'Member since ${accountCreationDate.year}'
                      : 'Membership date unavailable',
                  style: const TextStyle(
                    fontSize: 10,
                    color: muted,
                  ),
                ),
              ),

              const Icon(
                Icons.shield_outlined,
                size: 16,
                color: muted,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRoleBadge() {
    final isTechnician = widget.user.role.trim().toLowerCase() == 'technician';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: isTechnician ? const Color(0xFFFEF3C7) : const Color(0xFFEAF1FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isTechnician ? 'Technician (Pending Verification)' : 'Verified Homeowner',
        style: TextStyle(
          color: isTechnician ? const Color(0xFFD97706) : blue,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // TECHNICIAN CARD

  Widget technicianCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF1FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.handyman_outlined,
              color: blue,
              size: 20,
            ),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Technician Dashboard',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Switch to work profile and incoming jobs',
                  style: TextStyle(fontSize: 10, color: muted),
                ),
              ],
            ),
          ),

          TextButton(
            onPressed: () {
              showInfoDialog(
                'Technician Dashboard',
                'You switched to the technician dashboard (demo).',
              );
            },
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFEAF1FF),
              foregroundColor: blue,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 30),
            ),
            child: const Text(
              'Switch',
              style: TextStyle(fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }

  // SECTION TITLE

  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: muted,
          fontWeight: FontWeight.w600,
          fontSize: 10,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  // SECTION CARD

  Widget sectionCard(List<Widget> tiles) {
    return Container(
      decoration: cardDecoration(),
      child: Column(children: tiles),
    );
  }

  // SETTINGS TILE

  Widget settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            child: Row(
              children: [
                Container(
                  height: 34,
                  width: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F7FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: blue, size: 18),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 10,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: muted,
                ),
              ],
            ),
          ),
        ),

        if (showDivider)
          const Divider(
            height: 1,
            indent: 12,
            endIndent: 12,
            color: Color(0xFFE9EDF5),
          ),
      ],
    );
  }

  // CARD DECORATION

  BoxDecoration cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      border: Border.all(color: borderColor),
      borderRadius: BorderRadius.circular(12),
    );
  }

  // EDIT PROFILE DIALOG

  Future<void> showEditProfileDialog() async {
    final authViewModel = context.read<AuthViewModel>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return _EditProfileDialog(
          initialName: userName,
          initialPhone: phone,
          onSave: (newName, newPhone) async {
            await authViewModel.updateProfile(
              fullName: newName,
              phone: newPhone,
            );
          },
        );
      },
    );
  }

  // NOTIFICATION DIALOG

  void showNotificationDialog() {
    bool pushEnabled = true;
    bool smsEnabled = true;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Notification Preferences'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    title: const Text('Push Notifications'),
                    value: pushEnabled,
                    onChanged: (value) {
                      setDialogState(() {
                        pushEnabled = value;
                      });
                    },
                  ),
                  SwitchListTile(
                    title: const Text('SMS Notifications'),
                    value: smsEnabled,
                    onChanged: (value) {
                      setDialogState(() {
                        smsEnabled = value;
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // LANGUAGE DIALOG

  void showLanguageDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Select Language'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('English'),
                onTap: () => Navigator.pop(dialogContext),
              ),
              ListTile(
                title: const Text('Nepali'),
                onTap: () {
                  Navigator.pop(dialogContext);
                  showInfoDialog(
                    'Language',
                    'Nepali selected (demo only).',
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // LOGOUT DIALOG

  void showLogoutDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log Out'),
          content: const Text('Are you sure you want to log out?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  await context.read<AuthViewModel>().logoutUser();

                  // AuthWrapper handles navigation automatically.
                } catch (e) {
                  if (!mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Logout failed: $e'),
                    ),
                  );
                }
              },
              child: const Text(
                'Log Out',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
  }

  // GENERAL INFORMATION DIALOG

  void showInfoDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }
}

// EDIT PROFILE DIALOG WIDGET

class _EditProfileDialog extends StatefulWidget {
  final String initialName;
  final String initialPhone;

  final Future<void> Function(
      String name,
      String phone,
      ) onSave;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialPhone,
    required this.onSave,
  });

  @override
  State<_EditProfileDialog> createState() =>
      _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController nameController;
  late final TextEditingController phoneController;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    nameController = TextEditingController(
      text: widget.initialName,
    );

    phoneController = TextEditingController(
      text: widget.initialPhone,
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();

    super.dispose();
  }

  Future<void> saveProfile() async {
    final newName = nameController.text.trim();
    final newPhone = phoneController.text.trim();

    if (newName.isEmpty || newPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name and phone cannot be empty.'),
        ),
      );
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      await widget.onSave(newName, newPhone);

      if (!mounted) return;

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update profile: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profile'),

      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: nameController,
            enabled: !isSaving,
            decoration: const InputDecoration(
              labelText: 'Full Name',
            ),
          ),

          TextField(
            controller: phoneController,
            enabled: !isSaving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone',
            ),
          ),
        ],
      ),

      actions: [
        TextButton(
          onPressed: isSaving
              ? null
              : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: isSaving ? null : saveProfile,
          child: isSaving
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          )
              : const Text('Save'),
        ),
      ],
    );
  }
}

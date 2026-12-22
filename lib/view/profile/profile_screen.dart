import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../model/user_model.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/appearance_viewmodel.dart';
import '../../main.dart';
import 'notification_centre_screen.dart';
import '../booking/booking_history_screen.dart';
import '../favourites/favourite_technicians_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserModel user;

  const ProfileScreen({super.key, required this.user});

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
  late String address = widget.user.address;
  late bool? pushNotificationsEnabled = widget.user.pushNotificationsEnabled;
  late bool? smsNotificationsEnabled = widget.user.smsNotificationsEnabled;
  late String? preferredLanguage = widget.user.preferredLanguage;
  String _emergencyName = '';
  String _emergencyPhone = '';

  @override
  void initState() {
    super.initState();
    _loadEmergencyContact();
  }

  Future<void> _loadEmergencyContact() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _emergencyName =
          preferences.getString('fixio_emergency_name_${widget.user.uid}') ?? '';
      _emergencyPhone =
          preferences.getString('fixio_emergency_phone_${widget.user.uid}') ?? '';
    });
  }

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
    if (oldWidget.user.address != widget.user.address) {
      address = widget.user.address;
    }
    if (oldWidget.user.pushNotificationsEnabled !=
        widget.user.pushNotificationsEnabled) {
      pushNotificationsEnabled = widget.user.pushNotificationsEnabled;
    }
    if (oldWidget.user.smsNotificationsEnabled !=
        widget.user.smsNotificationsEnabled) {
      smsNotificationsEnabled = widget.user.smsNotificationsEnabled;
    }
    if (oldWidget.user.preferredLanguage != widget.user.preferredLanguage) {
      preferredLanguage = widget.user.preferredLanguage;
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
                  subtitle: address.trim().isEmpty
                      ? 'No saved address'
                      : address,
                  onTap: showEditAddressDialog,
                ),
                settingsTile(
                  icon: Icons.history_rounded,
                  title: 'Booking History',
                  subtitle: 'View past completed & cancelled services',
                  onTap: () {
                    final authUser = FirebaseAuth.instance.currentUser;
                    final customerId = authUser?.uid ?? widget.user.uid;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            BookingHistoryScreen(customerId: customerId),
                      ),
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.contact_phone_outlined,
                  title: 'Emergency Contacts',
                  subtitle: _emergencyName.isEmpty
                      ? 'Not configured'
                      : '$_emergencyName • $_emergencyPhone',
                  showDivider: false,
                  onTap: showEmergencyContactSheet,
                ),
              ]),

              const SizedBox(height: 20),

              sectionTitle('PREFERENCES'),
              sectionCard([
                settingsTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Notification Centre',
                  subtitle: 'View recent Fixio notifications',
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NotificationCentreScreen(),
                      ),
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.text_fields_rounded,
                  title: 'Appearance & Text Size',
                  subtitle: 'Adjust readability across Fixio',
                  onTap: showAppearanceSheet,
                ),
                settingsTile(
                  icon: Icons.notifications_none,
                  title: 'Notification Preferences',
                  subtitle: _notificationSummary,
                  onTap: showNotificationDialog,
                ),
                settingsTile(
                  icon: Icons.translate,
                  title: 'Language',
                  subtitle: preferredLanguage?.trim().isNotEmpty == true
                      ? preferredLanguage!.trim()
                      : 'Not configured',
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
                  subtitle: 'Support details unavailable',
                  onTap: () {
                    showInfoDialog(
                      'Help Center & Support',
                      'Support contact details are not available in the app.',
                    );
                  },
                ),
                settingsTile(
                  icon: Icons.gavel_outlined,
                  title: 'Fixio Service Terms & Privacy',
                  subtitle: 'Terms and privacy details',
                  showDivider: false,
                  onTap: () {
                    showInfoDialog(
                      'Terms & Privacy',
                      'Terms and privacy details are not available in the app.',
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
          LayoutBuilder(
            builder: (context, constraints) {
              final identity = Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName.trim().isEmpty ? 'Name unavailable' : userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email.trim().isEmpty ? 'Email unavailable' : email,
                      style: const TextStyle(fontSize: 11, color: muted),
                    ),
                    Text(
                      phone.trim().isEmpty ? 'Phone unavailable' : phone,
                      style: const TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              );
              final avatar = Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD6E4FF)),
                ),
                alignment: Alignment.center,
                child: Text(
                  userName.isNotEmpty ? userName.trim()[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: blue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
              final edit = OutlinedButton(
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
                child: const Text('Edit Profile', style: TextStyle(fontSize: 10)),
              );
              if (constraints.maxWidth < 320) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [avatar, const SizedBox(width: 12), identity],
                    ),
                    const SizedBox(height: 8),
                    Align(alignment: Alignment.centerLeft, child: edit),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  avatar,
                  const SizedBox(width: 12),
                  identity,
                  const SizedBox(width: 6),
                  edit,
                ],
              );
            },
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
                  style: const TextStyle(fontSize: 10, color: muted),
                ),
              ),

              const Icon(Icons.shield_outlined, size: 16, color: muted),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRoleBadge() {
    final role = widget.user.role.trim();
    final isTechnician = role.toLowerCase() == 'technician';
    final roleLabel = role.isEmpty
        ? 'Role unavailable'
        : role[0].toUpperCase() + role.substring(1);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: isTechnician ? const Color(0xFFFEF3C7) : const Color(0xFFEAF1FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        roleLabel,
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
            child: const Icon(Icons.handyman_outlined, color: blue, size: 20),
          ),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Technician Dashboard',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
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
                'Technician dashboard switching is not available yet.',
              );
            },
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFFEAF1FF),
              foregroundColor: blue,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 30),
            ),
            child: const Text('Switch', style: TextStyle(fontSize: 10)),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
                        style: const TextStyle(fontSize: 10, color: muted),
                      ),
                    ],
                  ),
                ),

                const Icon(Icons.chevron_right, size: 18, color: muted),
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
            if (mounted) {
              setState(() {
                userName = newName;
                phone = newPhone;
              });
            }
          },
        );
      },
    );
  }

  String get _notificationSummary {
    if (pushNotificationsEnabled == null && smsNotificationsEnabled == null) {
      return 'Not configured';
    }
    return [
      if (pushNotificationsEnabled != null)
        'Push ${pushNotificationsEnabled! ? 'on' : 'off'}',
      if (smsNotificationsEnabled != null)
        'SMS ${smsNotificationsEnabled! ? 'on' : 'off'}',
    ].join(', ');
  }

  Future<void> showEditAddressDialog() async {
    final updatedAddress = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _EditAddressDialog(
          initialAddress: address,
          onSave: (value) =>
              context.read<AuthViewModel>().updateCustomerSettings(address: value),
        ),
      ),
    );
    if (updatedAddress != null && mounted) {
      setState(() => address = updatedAddress);
    }
  }

  Future<void> showAppearanceSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + 24,
          ),
          child: Consumer<AppearanceViewModel>(
            builder: (context, appearance, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Appearance & Text Size',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<double>(
                    segments: const [
                      ButtonSegment(value: 0.9, label: Text('Small')),
                      ButtonSegment(value: 1, label: Text('Default')),
                      ButtonSegment(value: 1.1, label: Text('Large')),
                    ],
                    selected: {appearance.textScale},
                    onSelectionChanged: (values) {
                      appearance.setTextScale(values.first);
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F8FC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preview',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Fixio text remains clear and comfortable across every screen.',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> showEmergencyContactSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: _EmergencyContactSheet(
          userId: widget.user.uid,
          initialName: _emergencyName,
          initialPhone: _emergencyPhone,
          onSaved: (name, phone) {
            if (!mounted) return;
            setState(() {
              _emergencyName = name;
              _emergencyPhone = phone;
            });
          },
        ),
      ),
    );
  }

  // NOTIFICATION DIALOG

  void showNotificationDialog() {
    bool? pushEnabled = pushNotificationsEnabled;
    bool? smsEnabled = smsNotificationsEnabled;
    bool isSaving = false;
    String? errorMessage;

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
                    subtitle: pushEnabled == null
                        ? const Text('Not configured')
                        : null,
                    value: pushEnabled ?? false,
                    onChanged: (value) {
                      setDialogState(() {
                        pushEnabled = value;
                      });
                    },
                  ),
                  SwitchListTile(
                    title: const Text('SMS Notifications'),
                    subtitle: smsEnabled == null
                        ? const Text('Not configured')
                        : null,
                    value: smsEnabled ?? false,
                    onChanged: (value) {
                      setDialogState(() {
                        smsEnabled = value;
                      });
                    },
                  ),
                  if (errorMessage != null)
                    Text(
                      errorMessage!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  if (pushEnabled == null && smsEnabled == null)
                    const Text('Change a setting before saving.'),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Done'),
                ),
                ElevatedButton(
                  onPressed:
                      isSaving || (pushEnabled == null && smsEnabled == null)
                      ? null
                      : () async {
                          setDialogState(() {
                            isSaving = true;
                            errorMessage = null;
                          });
                          try {
                            await context
                                .read<AuthViewModel>()
                                .updateCustomerSettings(
                                  pushNotificationsEnabled: pushEnabled,
                                  smsNotificationsEnabled: smsEnabled,
                                );
                            if (pushEnabled == true) {
                              await fixioPushNotifications
                                  .setEnabled(true);
                            } else if (pushEnabled == false) {
                              await fixioPushNotifications
                                  .setEnabled(false);
                            }
                            if (!mounted) return;
                            setState(() {
                              if (pushEnabled != null) {
                                pushNotificationsEnabled = pushEnabled;
                              }
                              if (smsEnabled != null) {
                                smsNotificationsEnabled = smsEnabled;
                              }
                            });
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          } catch (error) {
                            setDialogState(() {
                              errorMessage =
                                  'Could not save preferences: $error';
                              isSaving = false;
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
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
                onTap: () => _saveLanguage(dialogContext, 'English'),
              ),
              ListTile(
                title: const Text('Nepali'),
                onTap: () => _saveLanguage(dialogContext, 'Nepali'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveLanguage(
    BuildContext dialogContext,
    String language,
  ) async {
    try {
      await context.read<AuthViewModel>().updateCustomerSettings(
        preferredLanguage: language,
      );
      if (!mounted) return;
      setState(() => preferredLanguage = language);
      if (dialogContext.mounted) Navigator.pop(dialogContext);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save language preference: $error')),
      );
    }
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

                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
                }
              },
              child: const Text('Log Out', style: TextStyle(color: Colors.red)),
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

  final Future<void> Function(String name, String phone) onSave;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialPhone,
    required this.onSave,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController nameController;
  late final TextEditingController phoneController;

  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    nameController = TextEditingController(text: widget.initialName);

    phoneController = TextEditingController(text: widget.initialPhone);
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
        const SnackBar(content: Text('Name and phone cannot be empty.')),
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
            decoration: const InputDecoration(labelText: 'Full Name'),
          ),
          TextField(
            controller: phoneController,
            enabled: !isSaving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: isSaving ? null : saveProfile,
          child: isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}

class _EditAddressDialog extends StatefulWidget {
  const _EditAddressDialog({
    required this.initialAddress,
    required this.onSave,
  });

  final String initialAddress;
  final Future<void> Function(String address) onSave;

  @override
  State<_EditAddressDialog> createState() => _EditAddressDialogState();
}

class _EditAddressDialogState extends State<_EditAddressDialog> {
  late final TextEditingController _addressController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.initialAddress);
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final value = _addressController.text.trim();
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await widget.onSave(value);
      if (mounted) Navigator.pop(context, value);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Could not save address: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saved Address',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _addressController,
          enabled: !_isSaving,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Service address',
            hintText: 'Street, building, unit and locality',
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 8),
          Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _EmergencyContactSheet extends StatefulWidget {
  const _EmergencyContactSheet({
    required this.userId,
    required this.initialName,
    required this.initialPhone,
    required this.onSaved,
  });

  final String userId;
  final String initialName;
  final String initialPhone;
  final void Function(String name, String phone) onSaved;

  @override
  State<_EmergencyContactSheet> createState() => _EmergencyContactSheetState();
}

class _EmergencyContactSheetState extends State<_EmergencyContactSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  String? _error;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _phoneController = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _error = 'Enter both a contact name and phone number.');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('fixio_emergency_name_${widget.userId}', name);
    await preferences.setString('fixio_emergency_phone_${widget.userId}', phone);
    if (!mounted) return;
    widget.onSaved(name, phone);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Emergency Contact',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameController,
            enabled: !_isSaving,
            decoration: const InputDecoration(
              labelText: 'Contact name',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneController,
            enabled: !_isSaving,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone number',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save emergency contact'),
            ),
          ),
        ],
      ),
    );
  }
}

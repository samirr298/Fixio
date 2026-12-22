import '../../model/user_model.dart';
import '../../model/emergency_request_model.dart';
import '../booking/customer_bookings_screen.dart';
import '../categories/service_categories.dart';

import 'package:flutter/material.dart';

import '../emergency/emergency_sos.dart';
import '../emergency/customer_emergency_history_screen.dart';
import '../emergency/emergency_eta_estimate.dart';
import '../emergency/emergency_request_stream.dart';
import '../profile/profile_screen.dart';
import '../profile/notification_centre_action.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/emergency_viewmodel.dart';

import 'package:firebase_auth/firebase_auth.dart';

import 'package:provider/provider.dart';

class CustomerDashboardScreen extends StatefulWidget {
  final UserModel user;

  const CustomerDashboardScreen({super.key, required this.user});

  @override
  State<CustomerDashboardScreen> createState() =>
      _CustomerDashboardScreenState();
}

class _CustomerDashboardScreenState extends State<CustomerDashboardScreen> {
  int _selectedIndex = 0;
  String? _categoryTitleForNextTab;

  late final Stream<UserModel?> _userStream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _userStream = context.read<AuthViewModel>().watchUserProfile(
      widget.user.uid,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Image.asset(
              'assets/images/logo.jpeg',
              height: 35,
              width: 35,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.build_circle, color: Colors.blue, size: 32),
            ),
            const SizedBox(width: 8),
            const Text(
              'Fixio',
              style: TextStyle(
                color: Colors.blue,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        actions: [
          NotificationCentreAction(userId: widget.user.uid),
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedIndex = 4;
              });
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Profile',
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 6),
                Icon(
                  Icons.account_circle_outlined,
                  color: Colors.blue,
                  size: 28,
                ),
                SizedBox(width: 8),
              ],
            ),
          ),
        ],
      ),
      body: StreamBuilder<UserModel?>(
        stream: _userStream,
        initialData: widget.user,
        builder: (context, snapshot) {
          final currentUser = snapshot.data ?? widget.user;

          switch (_selectedIndex) {
            case 0:
              return HomeContent(
                user: currentUser,
                onOpenCategories: (categoryTitle) {
                  setState(() {
                    _selectedIndex = 2;
                    _categoryTitleForNextTab = categoryTitle;
                  });
                },
              );
            case 1:
              return CustomerBookingsScreen(customerId: currentUser.uid);
            case 2:
              return CategoriesScreen(
                initialCategoryTitle: _categoryTitleForNextTab,
                onBookingCreated: () => setState(() => _selectedIndex = 1),
              );
            case 3:
              return const MessagesScreen();
            case 4:
              return ProfileScreen(user: currentUser);
            default:
              return HomeContent(user: currentUser);
          }
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Bookings',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.category),
            label: 'Categories',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome), label: 'AI'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

// Home Dashboard Content
class HomeContent extends StatelessWidget {
  final UserModel user;
  final void Function(String categoryTitle)? onOpenCategories;

  const HomeContent({super.key, required this.user, this.onOpenCategories});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x332563EB),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good day, ${user.fullName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'What do you need help with today?',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                const SizedBox(height: 16),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onOpenCategories?.call(''),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, color: Color(0xFF2563EB)),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Search services',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Color(0xFF2563EB),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _EmergencyActionCard(),
          const SizedBox(height: 16),
          _OngoingEmergencyCard(customerId: user.uid),
          const SizedBox(height: 24),
          Text(
            'Popular services',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth < 360 ? 2 : 3;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.05,
                children: [
                  _DashboardCategory(
                    icon: Icons.plumbing,
                    label: 'Plumbing',
                    categoryTitle: 'Plumbing',
                    onTap: onOpenCategories,
                  ),
                  _DashboardCategory(
                    icon: Icons.bolt_rounded,
                    label: 'Electrical',
                    categoryTitle: 'Electrical',
                    onTap: onOpenCategories,
                  ),
                  _DashboardCategory(
                    icon: Icons.kitchen_outlined,
                    label: 'Appliances',
                    categoryTitle: 'Appliances',
                    onTap: onOpenCategories,
                  ),
                  _DashboardCategory(
                    icon: Icons.handyman_outlined,
                    label: 'Repair',
                    categoryTitle: 'Repair',
                    onTap: onOpenCategories,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _EmergencyActionCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const EmergencySosScreen()),
      ),
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: const Row(
          children: [
            CircleAvatar(
              backgroundColor: Color(0xFFDC2626),
              foregroundColor: Colors.white,
              child: Icon(Icons.emergency_share_rounded),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Emergency assistance',
                    style: TextStyle(
                      color: Color(0xFF991B1B),
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Request urgent help from a technician',
                    style: TextStyle(color: Color(0xFF7F1D1D)),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: Color(0xFFDC2626),
              size: 18,
            ),
          ],
        ),
      ),
    ),
  );
}

class _OngoingEmergencyCard extends StatelessWidget {
  const _OngoingEmergencyCard({required this.customerId});

  final String customerId;

  @override
  Widget build(BuildContext context) {
    String? currentUid;
    try {
      currentUid = FirebaseAuth.instance.currentUser?.uid;
    } on FirebaseException {
      return const SizedBox.shrink();
    }
    if (currentUid != customerId) return const SizedBox.shrink();
    return StreamBuilder<List<EmergencyRequestModel>>(
      stream: context.read<EmergencyViewModel>().watchCustomerEmergencyRequests(
        customerId,
      ),
      builder: (context, snapshot) {
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        final terminal = {'completed', 'cancelled'};
        final active =
            [...?snapshot.data]
                .where(
                  (request) => !terminal.contains(request.status.toLowerCase()),
                )
                .toList()
              ..sort((a, b) {
                final aTime =
                    a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                final bTime =
                    b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
                return bTime.compareTo(aTime);
              });
        if (active.isEmpty) {
          return Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CustomerEmergencyHistoryScreen(),
                ),
              ),
              icon: const Icon(Icons.history),
              label: const Text('Emergency history'),
            ),
          );
        }
        final request = active.first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ongoing Emergency',
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    request.category.isEmpty
                        ? 'Emergency request'
                        : request.category,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(emergencyStatusLabel(request.status)),
                  if (request.createdAt != null)
                    Text(
                      emergencyTimestampLabel(context, request.createdAt),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (request.assignedTechnicianId != null)
                    const Text('Technician assigned'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EmergencyEtaEstimateScreen(requestId: request.id),
                      ),
                    ),
                    child: const Text('View Emergency'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CustomerEmergencyHistoryScreen(),
                  ),
                ),
                child: const Text('Emergency history'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DashboardCategory extends StatelessWidget {
  const _DashboardCategory({
    required this.icon,
    required this.label,
    required this.categoryTitle,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String categoryTitle;
  final void Function(String categoryTitle)? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onTap?.call(categoryTitle),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDDE4EF)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: const Color(0xFFEAF1FF),
                foregroundColor: const Color(0xFF2563EB),
                child: Icon(icon),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Temporary placeholders
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Messages'));
  }
}

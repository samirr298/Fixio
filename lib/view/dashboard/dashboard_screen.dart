import '../../model/user_model.dart';
import '../booking/customer_bookings_screen.dart';
import '../categories/service_categories.dart';

import 'package:flutter/material.dart';

import '../emergency/escalate_delayed_request_screen.dart';
import '../profile/profile_screen.dart';
import '../rating/rate_emergency_service_screen.dart';
import '../technicians/technician_list_screen.dart';
import '../technician/set_service_coverage_screen.dart';
import '../../viewmodel/auth_viewmodel.dart';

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
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedIndex = 4;
              });
            },
            child: const Row(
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
                SizedBox(width: 16),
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
              return HomeContent(user: currentUser);
            case 1:
              return CustomerBookingsScreen(customerId: currentUser.uid);
            case 2:
              return const CategoriesScreen();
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

  const HomeContent({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Welcome Banner
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0066FF), Color(0xFF0044BB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x330066FF),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${user.fullName}!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Connect with verified technicians for routine & 24/7 emergency repair.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const SetServiceCoverageScreen(
                                    isAuthorised: true,
                                  ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.map_rounded,
                          color: Color(0xFF0066FF),
                          size: 18,
                        ),
                        label: const Text(
                          'Coverage (US-30)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const EscalateDelayedRequestScreen(
                                    isAuthorised: true,
                                  ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.report_problem_rounded,
                          color: Color(0xFFDC2626),
                          size: 18,
                        ),
                        label: const Text(
                          'Escalate (US-26)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'Emergency & Services',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),

          const SizedBox(height: 12),

          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.35,
            children: [
              _buildMenuTile(
                context,
                title: 'Set Coverage (US-30)',
                subtitle: 'Radius & travel zones',
                icon: Icons.map_outlined,
                color: const Color(0xFF0066FF),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const SetServiceCoverageScreen(isAuthorised: true),
                    ),
                  );
                },
              ),
              _buildMenuTile(
                context,
                title: 'Escalate Delay (US-26)',
                subtitle: 'Unresponsive request help',
                icon: Icons.report_problem_outlined,
                color: const Color(0xFFDC2626),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const EscalateDelayedRequestScreen(
                        isAuthorised: true,
                      ),
                    ),
                  );
                },
              ),
              _buildMenuTile(
                context,
                title: 'Rate Service (US-25)',
                subtitle: 'Feedback & star rating',
                icon: Icons.star_rate_rounded,
                color: const Color(0xFFEAB308),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const RateEmergencyServiceScreen(isAuthorised: true),
                    ),
                  );
                },
              ),
              _buildMenuTile(
                context,
                title: 'Nearby Technicians',
                subtitle: 'Search & filter pros',
                icon: Icons.person_search_outlined,
                color: const Color(0xFF0066FF),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const TechnicianListScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ],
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

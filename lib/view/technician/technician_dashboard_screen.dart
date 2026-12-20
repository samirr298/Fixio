import 'package:flutter/material.dart';

import '../../model/user_model.dart';
import '../technician/manage_skills_services_screen.dart';
import '../technician/manage_working_hours_screen.dart';
import 'set_service_coverage_screen.dart';
import '../profile/profile_screen.dart';

class TechnicianDashboardScreen extends StatefulWidget {
  final UserModel user;

  const TechnicianDashboardScreen({
    super.key,
    required this.user,
  });

  @override
  State<TechnicianDashboardScreen> createState() =>
      _TechnicianDashboardScreenState();
}

class _TechnicianDashboardScreenState extends State<TechnicianDashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> technicianScreens = [
      TechnicianHomeTab(user: widget.user),
      const TechnicianRequestsTab(),
      const TechnicianJobsTab(),
      const TechnicianEarningsTab(),
      ProfileScreen(user: widget.user),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.handyman, color: Color(0xFF0066FF), size: 24),
            const SizedBox(width: 8),
            const Text(
              'Fixio Pro',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Technician Mode',
                style: TextStyle(
                  color: Color(0xFFD97706),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
      body: technicianScreens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFF0066FF),
        unselectedItemColor: const Color(0xFF64748B),
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.notifications_active_outlined),
            activeIcon: Icon(Icons.notifications_active),
            label: 'Requests',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.work_outline),
            activeIcon: Icon(Icons.work),
            label: 'My Jobs',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.account_balance_wallet_outlined),
            activeIcon: Icon(Icons.account_balance_wallet),
            label: 'Earnings',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class TechnicianHomeTab extends StatelessWidget {
  final UserModel user;

  const TechnicianHomeTab({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0066FF), Color(0xFF0044BB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hello, ${user.fullName}!',
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Manage your availability & service requests in Kathmandu Valley.',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const ManageSkillsServicesScreen()),
                        );
                      },
                      icon: const Icon(Icons.edit_note, color: Color(0xFF0066FF), size: 18),
                      label: const Text('Skills & Services (US-29)', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 12)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => SetServiceCoverageScreen(user: user)),
                        );
                      },
                      icon: const Icon(Icons.radar_rounded, color: Color(0xFF0066FF), size: 18),
                      label: const Text('Service Coverage (US-30)', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 12)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const ManageWorkingHoursScreen()),
                        );
                      },
                      icon: const Icon(Icons.access_time_rounded, color: Color(0xFF16A34A), size: 18),
                      label: const Text('Working Hours (US-31)', style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 12)),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.white),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text('Quick Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildStatCard('Pending Requests', '3', Icons.hourglass_top, const Color(0xFFD97706))),
              const SizedBox(width: 12),
              Expanded(child: _buildStatCard('Completed Jobs', '24', Icons.check_circle, const Color(0xFF16A34A))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
        ],
      ),
    );
  }
}

class TechnicianRequestsTab extends StatelessWidget {
  const TechnicianRequestsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Incoming Service & SOS Requests (Technician Mode)', style: TextStyle(color: Color(0xFF64748B))));
  }
}

class TechnicianJobsTab extends StatelessWidget {
  const TechnicianJobsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('My Active & Completed Jobs (Technician Mode)', style: TextStyle(color: Color(0xFF64748B))));
  }
}

class TechnicianEarningsTab extends StatelessWidget {
  const TechnicianEarningsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Technician Earnings & Payout History', style: TextStyle(color: Color(0xFF64748B))));
  }
}

import 'package:flutter/material.dart';

import 'manage_skills_services_screen.dart';
import 'technician_verification_screen.dart';

class TechnicianDashboardTabsScreen extends StatefulWidget {
  const TechnicianDashboardTabsScreen({super.key});

  @override
  State<TechnicianDashboardTabsScreen> createState() =>
      _TechnicianDashboardTabsScreenState();
}

class _TechnicianDashboardTabsScreenState
    extends State<TechnicianDashboardTabsScreen> {
  int _selectedIndex = 0;

  final List<Widget> _screens = const [
    TechnicianVerificationScreen(),
    ManageSkillsServicesScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _screens[_selectedIndex],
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
            icon: Icon(Icons.verified_user_outlined),
            activeIcon: Icon(Icons.verified_user),
            label: 'US-28 Verification',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.home_repair_service_outlined),
            activeIcon: Icon(Icons.home_repair_service),
            label: 'US-29 Skills Profile',
          ),
        ],
      ),
    );
  }
}

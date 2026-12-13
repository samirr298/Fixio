import 'package:flutter/material.dart';
import '../booking/schedule_estimate_screen.dart';
import '../technician_profile/technician_profile_screen.dart';

class TechnicianListScreen extends StatefulWidget {
  final bool isAuthorised;
  final String initialQuery;

  const TechnicianListScreen({
    super.key,
    this.isAuthorised = true,
    this.initialQuery = 'Plumbing repair',
  });

  @override
  State<TechnicianListScreen> createState() => _TechnicianListScreenState();
}

class _TechnicianListScreenState extends State<TechnicianListScreen> {
  late bool _isAuthorised;
  late TextEditingController _searchController;

  // Filter & Search States
  String _searchQuery = '';
  String _selectedSort = 'Top Rated'; // 'Top Rated', 'Nearest', 'Price: Low', 'Most Reviews'
  String _selectedRadius = '< 5 km'; // '< 5 km', '< 10 km', '< 25 km', 'Any Distance'
  bool _availableOnly = false;
  bool _isMapView = false;
  bool _simulateErrorMode = false;

  // Saved selection state
  Map<String, dynamic>? _selectedTechnicianRecord;

  // All Technician Data
  final List<Map<String, dynamic>> _allTechnicians = [
    {
      'id': 'tech-101',
      'name': 'Navam Shrestha',
      'rating': 4.9,
      'reviews': 128,
      'price': 40,
      'distanceKm': 1.2,
      'distance': '1.2 km away',
      'availability': 'Available today (in 45m)',
      'isAvailableNow': true,
      'specialty': 'Master Plumber',
      'tags': ['Master Plumber', 'Pipe Leak Expert', 'Emergency 24/7'],
      'image': 'https://images.unsplash.com/photo-1560250097-0b93528c311a?auto=format&fit=crop&q=80&w=200',
    },
    {
      'id': 'tech-102',
      'name': 'Bikash KC',
      'rating': 4.8,
      'reviews': 94,
      'price': 35,
      'distanceKm': 2.4,
      'distance': '2.4 km away',
      'availability': 'Available today',
      'isAvailableNow': true,
      'specialty': 'Drain Specialist',
      'tags': ['Drain Specialist', 'Water Heater', 'Fixture Install'],
      'image': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&q=80&w=200',
    },
    {
      'id': 'tech-103',
      'name': 'Maya Henderson',
      'rating': 5.0,
      'reviews': 67,
      'price': 45,
      'distanceKm': 3.1,
      'distance': '3.1 km away',
      'availability': 'Available today (from 3:00 PM)',
      'isAvailableNow': false,
      'specialty': 'Licensed Master',
      'tags': ['Diagnostic Audit', 'High-Pressure Pipes', 'Licensed Master'],
      'image': 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&q=80&w=200',
    },
    {
      'id': 'tech-104',
      'name': 'Anish Thapa',
      'rating': 4.7,
      'reviews': 112,
      'price': 38,
      'distanceKm': 4.8,
      'distance': '4.8 km away',
      'availability': 'Available today (in 1h)',
      'isAvailableNow': true,
      'specialty': 'Gas & Piping Specialist',
      'tags': ['Gas Leak Fix', 'Boiler Service', 'Safety Audit'],
      'image': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&q=80&w=200',
    },
    {
      'id': 'tech-105',
      'name': 'Sujan Maharjan',
      'rating': 4.9,
      'reviews': 204,
      'price': 50,
      'distanceKm': 7.2,
      'distance': '7.2 km away',
      'availability': 'Available tomorrow',
      'isAvailableNow': false,
      'specialty': 'Master Electrician',
      'tags': ['Circuit Breaker', 'Rewiring', 'Commercial'],
      'image': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&q=80&w=200',
    },
  ];

  @override
  void initState() {
    super.initState();
    _isAuthorised = widget.isAuthorised;
    _searchQuery = widget.initialQuery;
    _searchController = TextEditingController(text: widget.initialQuery);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Filter Logic
  List<Map<String, dynamic>> get _filteredTechnicians {
    if (_simulateErrorMode) return [];

    return _allTechnicians.where((tech) {
      // 1. Search Query Filter
      final query = _searchQuery.toLowerCase().trim();
      final nameMatches = tech['name'].toString().toLowerCase().contains(query);
      final specialtyMatches =
          tech['specialty'].toString().toLowerCase().contains(query);
      final tagsMatches = (tech['tags'] as List<String>)
          .any((tag) => tag.toLowerCase().contains(query));

      final matchesQuery = query.isEmpty ||
          nameMatches ||
          specialtyMatches ||
          tagsMatches ||
          query.contains('plumb') ||
          query.contains('repair');

      // 2. Radius Filter
      bool matchesRadius = true;
      final dist = tech['distanceKm'] as double;
      if (_selectedRadius == '< 5 km') {
        matchesRadius = dist <= 5.0;
      } else if (_selectedRadius == '< 10 km') {
        matchesRadius = dist <= 10.0;
      } else if (_selectedRadius == '< 25 km') {
        matchesRadius = dist <= 25.0;
      }

      // 3. Availability Filter
      bool matchesAvailability = true;
      if (_availableOnly) {
        matchesAvailability = tech['isAvailableNow'] == true;
      }

      return matchesQuery && matchesRadius && matchesAvailability;
    }).toList()
      ..sort((a, b) {
        if (_selectedSort == 'Top Rated') {
          return (b['rating'] as double).compareTo(a['rating'] as double);
        } else if (_selectedSort == 'Nearest') {
          return (a['distanceKm'] as double).compareTo(b['distanceKm'] as double);
        } else if (_selectedSort == 'Price: Low') {
          return (a['price'] as int).compareTo(b['price'] as int);
        } else if (_selectedSort == 'Most Reviews') {
          return (b['reviews'] as int).compareTo(a['reviews'] as int);
        }
        return 0;
      });
  }

  // Authorization Check & Action (Criterion 1)
  void _checkAuthorizationAndProceed(VoidCallback onAuthorized) {
    if (!_isAuthorised) {
      _showUnauthorizedDialog();
    } else {
      onAuthorized();
    }
  }

  // Dialog for Unauthorized User (Criterion 1)
  void _showUnauthorizedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_outline_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Text('Authorization Required'),
          ],
        ),
        content: const Text(
          'Please authorize your emergency customer account to view full profiles and book nearby technicians.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isAuthorised = true;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Account Authorized as Emergency Customer!'),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0066FF),
            ),
            child: const Text('Authorize Now', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // Handle Technician Booking (Criterion 4)
  void _handleBookTechnician(Map<String, dynamic> tech) {
    _checkAuthorizationAndProceed(() {
      setState(() {
        _selectedTechnicianRecord = {
          'techId': tech['id'],
          'name': tech['name'],
          'price': tech['price'],
          'specialty': tech['specialty'],
          'timestamp': DateTime.now().toIso8601String(),
        };
      });

      _showBookingConfirmationModal(tech);
    });
  }

  // Booking Confirmation Bottom Sheet (Criterion 4)
  void _showBookingConfirmationModal(Map<String, dynamic> tech) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Header Badge
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF0066FF),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Technician Selected & Saved',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Saved Record ID: ${_selectedTechnicianRecord!['techId']}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Summary Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFFE2E8F0),
                          child: Text(
                            tech['name'].toString().substring(0, 1),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tech['name'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                tech['specialty'],
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '\$${tech['price']}/hr',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0066FF),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: Color(0xFFE2E8F0)),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Distance',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        ),
                        Text(
                          tech['distance'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Earliest Availability',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
                        ),
                        Text(
                          tech['availability'],
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF16A34A),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const TechnicianProfileScreen(),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'View Profile',
                        style: TextStyle(
                          color: Color(0xFF0F172A),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ScheduleEstimateScreen(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0066FF),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Proceed to Schedule',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _filteredTechnicians;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Authorization Banner (Criterion 1)
                if (!_isAuthorised)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.gpp_maybe_rounded,
                            color: Color(0xFFDC2626), size: 18),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Unauthorised mode: Authorize to book technicians.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(0xFF991B1B),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _showUnauthorizedDialog,
                          child: const Text(
                            'Authorize',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFDC2626),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // 2. Filter Chips Row (Criterion 2)
                const SizedBox(height: 8),
                _buildFilterRow(),
                const SizedBox(height: 12),

                // 3. Results Count & Map Toggle (Criterion 2)
                _buildResultsHeader(results.length),
                const SizedBox(height: 12),

                // 4. AI Smart Triage Banner (Matching Figma)
                _buildAIBanner(),
                const SizedBox(height: 12),

                // 5. Error Banner if Action Cannot Be Completed (Criterion 3 & 5)
                if (results.isEmpty) _buildNoResultsOrErrorBanner(),
              ],
            ),
          ),

          // Map View vs List View
          if (_isMapView)
            SliverToBoxAdapter(child: _buildMapViewSimulation(results))
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  return _buildTechnicianCard(results[index]);
                },
                childCount: results.length,
              ),
            ),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  // App Bar Search Header (Matching Figma Screenshot 07)
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
        onPressed: () {
          if (Navigator.canPop(context)) {
            Navigator.pop(context);
          }
        },
      ),
      titleSpacing: 0,
      title: Container(
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const SizedBox(width: 10),
            const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  hintText: 'Search plumbing, electrical...',
                  hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (val) {
                  setState(() {
                    _searchQuery = val;
                  });
                },
              ),
            ),
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: () {
                  setState(() {
                    _searchQuery = '';
                    _searchController.clear();
                  });
                },
                child: const Icon(Icons.close_rounded,
                    color: Color(0xFF64748B), size: 18),
              ),
            const SizedBox(width: 10),
          ],
        ),
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
          ),
          child: IconButton(
            icon: Icon(
              _simulateErrorMode
                  ? Icons.error_outline_rounded
                  : Icons.tune_rounded,
              color: _simulateErrorMode
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF0F172A),
              size: 20,
            ),
            onPressed: () {
              // Toggle Error Mode to test Acceptance Criterion 5
              setState(() {
                _simulateErrorMode = !_simulateErrorMode;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _simulateErrorMode
                        ? 'Simulating No Results / Error State (Criterion 5)'
                        : 'Restored Normal Search State',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // Filter Chips Row
  Widget _buildFilterRow() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          // Sort Dropdown Chip
          _buildDropdownFilterChip(
            label: 'Sort: $_selectedSort',
            isSelected: true,
            onTap: _showSortPicker,
          ),
          const SizedBox(width: 8),

          // Location Radius Chip
          _buildDropdownFilterChip(
            label: 'Location: Nearby ($_selectedRadius)',
            isSelected: false,
            onTap: _showRadiusPicker,
          ),
          const SizedBox(width: 8),

          // Available Now Toggle Chip
          GestureDetector(
            onTap: () {
              setState(() {
                _availableOnly = !_availableOnly;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _availableOnly
                    ? const Color(0xFFEFF6FF)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _availableOnly
                      ? const Color(0xFF0066FF)
                      : const Color(0xFFCBD5E1),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Available Now',
                    style: TextStyle(
                      color: _availableOnly
                          ? const Color(0xFF0066FF)
                          : const Color(0xFF0F172A),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0066FF) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFF0066FF) : const Color(0xFFCBD5E1),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF0F172A),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  void _showSortPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Sort Technicians By',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ...['Top Rated', 'Nearest', 'Price: Low', 'Most Reviews'].map((option) {
              return ListTile(
                title: Text(option),
                trailing: _selectedSort == option
                    ? const Icon(Icons.check, color: Color(0xFF0066FF))
                    : null,
                onTap: () {
                  setState(() {
                    _selectedSort = option;
                  });
                  Navigator.pop(context);
                },
              );
            }),
          ],
        );
      },
    );
  }

  void _showRadiusPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Select Location Radius',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            ...['< 5 km', '< 10 km', '< 25 km', 'Any Distance'].map((option) {
              return ListTile(
                title: Text(option),
                trailing: _selectedRadius == option
                    ? const Icon(Icons.check, color: Color(0xFF0066FF))
                    : null,
                onTap: () {
                  setState(() {
                    _selectedRadius = option;
                  });
                  Navigator.pop(context);
                },
              );
            }),
          ],
        );
      },
    );
  }

  // Results Header & Map View Toggle
  Widget _buildResultsHeader(int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$count qualified technicians nearby',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          GestureDetector(
            onTap: () {
              setState(() {
                _isMapView = !_isMapView;
              });
            },
            child: Row(
              children: [
                Icon(
                  _isMapView ? Icons.list_rounded : Icons.map_outlined,
                  color: const Color(0xFF0066FF),
                  size: 18,
                ),
                const SizedBox(width: 4),
                Text(
                  _isMapView ? 'List view' : 'Map view',
                  style: const TextStyle(
                    color: Color(0xFF0066FF),
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // AI Banner Matching Figma
  Widget _buildAIBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0066FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Smart Triage Active',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Showing verified leak & pipe burst specialists',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF93C5FD)),
              ),
              child: const Text(
                '98%\nmatch',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0066FF),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // No Results / Error Banner (Criterion 3 & 5)
  Widget _buildNoResultsOrErrorBanner() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.warning_amber_rounded,
                  color: Color(0xFFDC2626), size: 22),
              SizedBox(width: 8),
              Text(
                'No Available Technicians Found',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Color(0xFF991B1B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'We could not find technicians matching "$_searchQuery" within $_selectedRadius.',
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFB91C1C),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _simulateErrorMode = false;
                    _searchQuery = '';
                    _searchController.clear();
                    _selectedRadius = 'Any Distance';
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                ),
                child: const Text('Expand Distance to Any', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _simulateErrorMode = false;
                    _searchQuery = '';
                    _searchController.clear();
                    _availableOnly = false;
                    _selectedRadius = '< 5 km';
                  });
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F172A),
                  side: const BorderSide(color: Color(0xFFCBD5E1)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                ),
                child: const Text('Reset Filters', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Interactive Map View Simulation (Criterion 2)
  Widget _buildMapViewSimulation(List<Map<String, dynamic>> techs) {
    return Container(
      height: 380,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Stack(
        children: [
          // Map Background Grid
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(Icons.map_rounded, size: 64, color: Color(0xFF93C5FD)),
                SizedBox(height: 8),
                Text(
                  'Interactive Technician Map',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E40AF),
                  ),
                ),
                Text(
                  'Showing real-time positions nearby',
                  style: TextStyle(fontSize: 12, color: Color(0xFF3B82F6)),
                ),
              ],
            ),
          ),

          // Simulated Pins
          ...techs.asMap().entries.map((entry) {
            final idx = entry.key;
            final tech = entry.value;

            final topPos = 40.0 + (idx * 65.0) % 240;
            final leftPos = 30.0 + (idx * 110.0) % 260;

            return Positioned(
              top: topPos,
              left: leftPos,
              child: GestureDetector(
                onTap: () => _handleBookTechnician(tech),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0066FF),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x330066FF),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_pin_circle_rounded,
                          color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '${tech['name']} (\$${tech['price']})',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // Individual Technician Card (Matching Figma Frame 07)
  Widget _buildTechnicianCard(Map<String, dynamic> tech) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Avatar, Name, Rating, Price
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: const Color(0xFFEFF6FF),
                    backgroundImage: NetworkImage(tech['image']),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          tech['name'],
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF0066FF),
                          size: 16,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            color: Color(0xFFEAB308), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '${tech['rating']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '(${tech['reviews']} reviews)',
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'From',
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '\$${tech['price']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const TextSpan(
                          text: '/hr',
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Skill Tags Row
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: (tech['tags'] as List<String>).map((tag) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag,
                  style: const TextStyle(
                    color: Color(0xFF0066FF),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 12),

          // Distance & Availability Row
          Row(
            children: [
              const Icon(Icons.navigation_outlined,
                  size: 15, color: Color(0xFF64748B)),
              const SizedBox(width: 4),
              Text(
                tech['distance'],
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.0),
                child: Text('•', style: TextStyle(color: Color(0xFF94A3B8))),
              ),
              const Icon(Icons.check_circle_outline_rounded,
                  size: 15, color: Color(0xFF10B981)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  tech['availability'],
                  style: const TextStyle(
                    color: Color(0xFF10B981),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Buttons Row: View Profile & Book
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () {
                      _checkAuthorizationAndProceed(() {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const TechnicianProfileScreen(),
                          ),
                        );
                      });
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFFEFF6FF),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'View Profile',
                      style: TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: () => _handleBookTechnician(tech),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0066FF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Book',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Bottom Navigation Bar
  Widget _buildBottomNavigationBar() {
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      selectedItemColor: const Color(0xFF0066FF),
      unselectedItemColor: const Color(0xFF64748B),
      currentIndex: 1,
      selectedFontSize: 10,
      unselectedFontSize: 10,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.grid_view),
          label: 'Categories',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.calendar_today_outlined),
          label: 'Bookings',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.smart_toy_outlined),
          label: 'AI Assist',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    );
  }
}

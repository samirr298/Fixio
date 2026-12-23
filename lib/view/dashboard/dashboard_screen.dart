import '../../model/user_model.dart';
import '../../model/emergency_request_model.dart';
import '../booking/customer_bookings_screen.dart';
import '../categories/service_categories.dart';
import '../favourites/favourite_technicians_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:glassmorphism/glassmorphism.dart';

import '../emergency/emergency_sos.dart';
import '../emergency/customer_emergency_history_screen.dart';
import '../emergency/emergency_eta_estimate.dart';
import '../emergency/emergency_request_stream.dart';
import '../profile/profile_screen.dart';
import '../profile/notification_centre_action.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/emergency_viewmodel.dart';
import '../../viewmodel/categories_viewmodel.dart';
import '../../widgets/common/fixio_components.dart';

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
  void initState() {
    super.initState();
    _userStream = context.read<AuthViewModel>().watchUserProfile(
      widget.user.uid,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.user.isCustomer) {
      return const Scaffold(
        body: Center(
          child: Text('This dashboard is only available to customer accounts.'),
        ),
      );
    }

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
          IconButton(
            tooltip: 'Profile',
            onPressed: () {
              setState(() {
                _selectedIndex = 4;
              });
            },
            icon: const Icon(Icons.account_circle_outlined),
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
                    _selectedIndex = 1;
                    _categoryTitleForNextTab = categoryTitle;
                  });
                },
              );
            case 1:
              return CategoriesScreen(
                initialCategoryTitle: _categoryTitleForNextTab,
                onBookingCreated: () => setState(() => _selectedIndex = 2),
              );
            case 2:
              return CustomerBookingsScreen(customerId: currentUser.uid);
            case 3:
              return const FavouriteTechniciansScreen();
            case 4:
              return ProfileScreen(user: currentUser);
            default:
              return HomeContent(user: currentUser);
          }
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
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
    final categoryViewModel = context.watch<CategoryViewModel?>();
    final categories = (categoryViewModel?.categories ?? const []).toList()
      ..sort((left, right) {
        if (left.isPopular == right.isPopular) return 0;
        return left.isPopular ? -1 : 1;
      });
    final visibleCategories = categories.take(4).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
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
            child: GlassmorphicContainer(
              borderRadius: 24,
              blur: 10,
              border: 1,
              linearGradient: const LinearGradient(
                colors: [Color(0x33FFFFFF), Color(0x14FFFFFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderGradient: const LinearGradient(
                colors: [Color(0x66FFFFFF), Color(0x22FFFFFF)],
              ),
              padding: const EdgeInsets.all(18),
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
                            Icon(
                              Icons.search_rounded,
                              color: Color(0xFF2563EB),
                            ),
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
          ),
          const SizedBox(height: 24),
          _EmergencyActionCard(),
          const SizedBox(height: 16),
          _OngoingEmergencyCard(customerId: user.uid),
          const SizedBox(height: 24),
          Text(
            'Browse services',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          if (visibleCategories.isEmpty && categoryViewModel?.isLoading == true)
            const Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(width: 150, child: FixioSkeletonCard(height: 110)),
                SizedBox(width: 150, child: FixioSkeletonCard(height: 110)),
              ],
            )
          else if (visibleCategories.isEmpty &&
              categoryViewModel?.errorMessage != null)
            FixioEmptyState(
              icon: Icons.error_outline,
              title: 'Services unavailable',
              message:
                  categoryViewModel?.errorMessage ?? 'Unable to load services.',
              actionLabel: 'Try again',
              onAction: categoryViewModel?.loadCategories,
            )
          else if (visibleCategories.isEmpty)
            const FixioEmptyState(
              icon: Icons.category_outlined,
              title: 'No services available',
              message: 'Service categories will appear here when they are available.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth < 360 ? 2 : 3;
                final categoryTiles = visibleCategories
                    .map(
                      (category) => _DashboardCategory(
                        icon: _dashboardCategoryIcon(
                          category.icon,
                          category.title,
                        ),
                        label: category.title,
                        categoryTitle: category.title,
                        onTap: onOpenCategories,
                      ),
                    )
                    .toList();
                return AnimationLimiter(
                  child: GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.05,
                    children: List.generate(
                      categoryTiles.length,
                      (index) => AnimationConfiguration.staggeredGrid(
                        position: index,
                        columnCount: crossAxisCount,
                        duration: const Duration(milliseconds: 350),
                        child: ScaleAnimation(
                          child: FadeInAnimation(child: categoryTiles[index]),
                        ),
                      ),
                    ),
                  ),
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

IconData _dashboardCategoryIcon(String icon, String title) {
  switch (icon.trim().toLowerCase()) {
    case 'plumbing':
      return Icons.plumbing;
    case 'electrical':
    case 'bolt':
      return Icons.bolt_rounded;
    case 'appliances':
    case 'kitchen':
      return Icons.kitchen_outlined;
    case 'heating':
    case 'heating_ac':
    case 'ac_unit':
      return Icons.ac_unit;
    case 'carpentry':
    case 'handyman':
      return Icons.handyman_outlined;
    case 'painting':
    case 'paint':
      return Icons.format_paint_outlined;
    default:
      return title.toLowerCase().contains('repair')
          ? Icons.home_repair_service_outlined
          : Icons.category_outlined;
  }
}

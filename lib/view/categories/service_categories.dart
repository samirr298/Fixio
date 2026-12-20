import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/service_model.dart';
import '../../repository/service_repository.dart';
import '../../services/location_service.dart';
import '../../utils/service_catalogue.dart';
import '../../utils/service_id_helper.dart';
import '../booking/booking_screen.dart';
import '../../view/technicians/technician_results_screen.dart';
import '../../viewmodel/categories_viewmodel.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String searchQuery = '';
  Future<List<Service>>? _serviceCatalogueFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _serviceCatalogueFuture ??= context.read<ServiceRepository>().getServices();
  }

  Future<void> searchTechnicians(String serviceName) async {
    try {
      // Get customer's current location
      final position = await LocationService().getCurrentLocation();

      if (!mounted) return;

      // Open technician results screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TechnicianResultsScreen(
            serviceName: serviceName,
            customerLatitude: position.latitude,
            customerLongitude: position.longitude,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to get your location: $e')),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<CategoryViewModel>(context, listen: false);
      if (viewModel.categories.isEmpty && !viewModel.isLoading) {
        viewModel.loadCategories();
      }
    });
  }

  IconData getCategoryIcon(String iconName) {
    switch (iconName.toLowerCase()) {
      case 'plumbing':
        return Icons.plumbing;
      case 'bolt':
      case 'electrical':
        return Icons.bolt;
      case 'kitchen':
      case 'appliances':
        return Icons.kitchen_outlined;
      case 'ac_unit':
      case 'heating':
      case 'heating & ac':
      case 'heating_ac':
        return Icons.ac_unit;
      case 'handyman':
      case 'carpentry':
        return Icons.handyman_outlined;
      case 'paint':
      case 'painting':
        return Icons.format_paint_outlined;
      default:
        return Icons.home_repair_service;
    }
  }

  List<Service> _activeCanonicalServices(List<Service> services) {
    final query = searchQuery.trim().toLowerCase();
    return ServiceCatalogue.activeCanonicalServices(services)
        .where(
          (service) =>
              ServiceIdHelper.canonicalTradeNames.entries
                  .firstWhere((trade) => trade.value == service.canonicalId)
                  .key
                  .toLowerCase()
                  .contains(query) ||
              service.title.toLowerCase().contains(query),
        )
        .toList(growable: false);
  }

  void _reloadServiceCatalogue() {
    setState(() {
      _serviceCatalogueFuture = context.read<ServiceRepository>().getServices();
    });
  }

  Widget _buildServiceCatalogue() {
    return FutureBuilder<List<Service>>(
      future: _serviceCatalogueFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Unable to load the service catalogue.'),
              TextButton(
                onPressed: _reloadServiceCatalogue,
                child: const Text('Try again'),
              ),
            ],
          );
        }

        final allServices = ServiceCatalogue.activeCanonicalServices(
          snapshot.data ?? const [],
        );
        final services = _activeCanonicalServices(allServices);
        if (allServices.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'No active services are available yet. Please try again later.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                TextButton(
                  onPressed: _reloadServiceCatalogue,
                  child: const Text('Refresh catalogue'),
                ),
              ],
            ),
          );
        }
        if (services.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No services match your search.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          );
        }

        return Column(
          children: services.map((service) {
            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFD6DFF0)),
              ),
              child: ListTile(
                leading: Icon(
                  getCategoryIcon(service.canonicalId),
                  color: Colors.blue,
                ),
                title: Text(service.title),
                subtitle: const Text('Tap to start a booking'),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        CreateBookingScreen(initialServiceName: service.title),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoryViewModel = Provider.of<CategoryViewModel>(context);

    final filteredCategories = categoryViewModel.categories.where((category) {
      if (category.title.trim().isEmpty) return false;
      final title = category.title.toLowerCase();
      final services = category.subServices
          .where((service) => service.trim().isNotEmpty)
          .join(' ')
          .toLowerCase();

      return title.contains(searchQuery.toLowerCase()) ||
          services.contains(searchQuery.toLowerCase());
    }).toList();

    Widget contentWidget;

    if (categoryViewModel.isLoading) {
      contentWidget = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (categoryViewModel.errorMessage != null) {
      contentWidget = Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(
          child: Column(
            children: [
              Text(
                categoryViewModel.errorMessage!,
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
              const SizedBox(height: 10),
              ElevatedButton(
                onPressed: () {
                  categoryViewModel.loadCategories();
                },
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    } else if (filteredCategories.isEmpty) {
      contentWidget = const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Text(
            'No service categories found.',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
      );
    } else {
      contentWidget = Column(
        children: filteredCategories.map((category) {
          final services = category.subServices
              .where((service) => service.trim().isNotEmpty)
              .toList();

          return Card(
            color: Colors.white,
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFD6DFF0)),
            ),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 10),
              childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  getCategoryIcon(category.icon),
                  color: Colors.blue,
                  size: 18,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      category.title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (category.isPopular)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF1FF),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Popular',
                        style: TextStyle(
                          color: Colors.blue,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Text(
                '${services.length} core sub-services',
                style: const TextStyle(fontSize: 10),
              ),
              children: services.map((service) {
                return InkWell(
                  onTap: () {
                    searchTechnicians(service);
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F7FC),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            service,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_ios,
                          size: 11,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,

      // APP BAR
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'Services & Categories',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ),

      // BODY
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 8),
              child: Text(
                'Browse services',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            _buildServiceCatalogue(),
            const SizedBox(height: 8),
            // SEARCH BAR
            TextField(
              onChanged: (value) {
                setState(() {
                  searchQuery = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Search services & categories',
                hintStyle: const TextStyle(fontSize: 12, color: Colors.grey),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 18,
                  color: Colors.grey,
                ),
                filled: true,
                fillColor: const Color(0xFFF7F8FC),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD6DFF0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFD6DFF0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.blue),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // AI BANNER
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF1FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6DFF0)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.smart_toy_outlined,
                      color: Colors.blue,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need help identifying an issue?',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Camera-based diagnosis is not available yet.',
                          style: TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    size: 12,
                    color: Colors.blue,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // SECTION HEADER
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Core Diagnostics & Repairs',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
                Text(
                  '${filteredCategories.length} Disciplines',
                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ],
            ),

            const SizedBox(height: 10),

            contentWidget,

            const SizedBox(height: 14),

            // VERIFIED BANNER
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFD6DFF0)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: Colors.blue,
                    size: 18,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Technician verification status is shown on each profile.',
                      style: TextStyle(fontSize: 10, color: Colors.black54),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

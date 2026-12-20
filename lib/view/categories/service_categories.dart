import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/service_model.dart';
import '../../model/service_category_model.dart';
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

  ServiceCategory? _categoryForService(
    List<ServiceCategory> categories,
    String serviceId,
  ) {
    for (final category in categories) {
      if (ServiceIdHelper.fromName(category.title) == serviceId) {
        return category;
      }
    }
    return null;
  }

  List<Service> _activeCanonicalServices(
    List<Service> services,
    List<ServiceCategory> categories,
  ) {
    final query = searchQuery.trim().toLowerCase();
    return ServiceCatalogue.activeCanonicalServices(services)
        .where((service) {
          final category = _categoryForService(categories, service.canonicalId);
          final matchingTrade = ServiceIdHelper.canonicalTradeNames.entries
              .where((trade) => trade.value == service.canonicalId)
              .any((trade) => trade.key.toLowerCase().contains(query));
          final matchingSubService =
              category?.subServices.any(
                (subService) => subService.toLowerCase().contains(query),
              ) ??
              false;
          return matchingTrade ||
              service.title.toLowerCase().contains(query) ||
              matchingSubService;
        })
        .toList(growable: false);
  }

  void _reloadServiceCatalogue() {
    setState(() {
      _serviceCatalogueFuture = context.read<ServiceRepository>().getServices();
    });
  }

  Widget _buildServiceCatalogue(List<ServiceCategory> categories) {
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
        final services = _activeCanonicalServices(allServices, categories);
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: services.expand((service) {
            final category = _categoryForService(
              categories,
              service.canonicalId,
            );
            final subServices =
                category?.subServices
                    .map((subService) => subService.trim())
                    .where((subService) => subService.isNotEmpty)
                    .toSet()
                    .toList() ??
                const <String>[];

            return [
              Card(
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
                      builder: (_) => CreateBookingScreen(
                        initialServiceName: service.title,
                      ),
                    ),
                  ),
                ),
              ),
              if (subServices.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 10),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: subServices
                        .map(
                          (subService) => ActionChip(
                            label: Text(subService),
                            onPressed: () => searchTechnicians(subService),
                          ),
                        )
                        .toList(),
                  ),
                ),
            ];
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoryViewModel = context.watch<CategoryViewModel>();
    final categories = categoryViewModel.categories;

    return Scaffold(
      backgroundColor: Colors.white,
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
            const SizedBox(height: 8),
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
            _buildServiceCatalogue(categories),
            if (categoryViewModel.errorMessage != null) ...[
              Text(
                'Technician sub-services could not be loaded.',
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
              TextButton(
                onPressed: categoryViewModel.loadCategories,
                child: const Text('Retry'),
              ),
            ],

            const SizedBox(height: 12),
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
            const SizedBox(height: 14),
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

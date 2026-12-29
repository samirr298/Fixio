import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';
import 'package:smart_shimmer_ui/smart_shimmer_ui.dart';

import '../../model/service_model.dart';
import '../../model/service_category_model.dart';
import '../../repository/service_repository.dart';
import '../../services/location_service.dart';
import '../../utils/service_catalogue.dart';
import '../../utils/service_id_helper.dart';
import '../../view/technicians/technician_results_screen.dart';
import '../../viewmodel/categories_viewmodel.dart';
import '../../widgets/common/fixio_components.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({
    super.key,
    this.initialCategoryTitle,
    this.initialServiceName,
    this.onBookingCreated,
  });

  final String? initialCategoryTitle;
  final String? initialServiceName;
  final VoidCallback? onBookingCreated;

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String searchQuery = '';
  String? _selectedCategoryTitle;
  Future<List<Service>>? _serviceCatalogueFuture;

  @override
  void initState() {
    super.initState();
    _selectedCategoryTitle = widget.initialCategoryTitle;
    searchQuery = widget.initialServiceName ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<CategoryViewModel>(context, listen: false);
      if (viewModel.categories.isEmpty && !viewModel.isLoading) {
        viewModel.loadCategories();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _serviceCatalogueFuture ??= context.read<ServiceRepository>().getServices();
  }

  Future<void> searchTechnicians(
    String serviceName, {
    required String serviceCategory,
  }) async {
    final serviceId = ServiceIdHelper.fromSkillLabel(
      serviceName,
      serviceCategory: serviceCategory,
    );
    if (!ServiceIdHelper.canonicalTradeIds.contains(serviceId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This service is not available for technician search.'),
        ),
      );
      return;
    }

    try {
      final position = await LocationService().getCurrentLocation();
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TechnicianResultsScreen(
            serviceName: serviceName,
            serviceId: serviceId,
            customerLatitude: position.latitude,
            customerLongitude: position.longitude,
            onBookingCreated: widget.onBookingCreated,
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
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                SmartShimmerListTile(),
                SmartShimmerListTile(),
                SmartShimmerListTile(),
              ],
            ),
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
        final categoryTitles = categories
            .map((category) => category.title.trim().toLowerCase())
            .toSet();
        final services = _activeCanonicalServices(allServices, categories)
            .where(
              (service) =>
                  !categoryTitles.contains(service.title.trim().toLowerCase()),
            )
            .toList(growable: false);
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
            final displayName = ServiceIdHelper.canonicalTradeNames.entries
                .firstWhere(
                  (entry) => entry.value == service.canonicalId,
                  orElse: () => MapEntry(service.title, service.canonicalId),
                )
                .key;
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
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: const Color(0xFFEAF1FF),
                    child: Icon(
                      getCategoryIcon(service.canonicalId),
                      color: Colors.blue,
                      size: 24,
                    ),
                  ),
                  title: Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text('Find a technician'),
                  trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                  onTap: () => searchTechnicians(
                    displayName,
                    serviceCategory: category?.title ?? displayName,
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
                            onPressed: () => searchTechnicians(
                              subService,
                              serviceCategory: category?.title ?? displayName,
                            ),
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
    final selectedCategory = categories
        .where((category) => category.title == _selectedCategoryTitle)
        .firstOrNull;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8FC),
      appBar: AppBar(
        title: const Text('Services'),
        backgroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose a service',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose a category or job to find a technician.',
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 16),
              TextField(
                onChanged: (value) => setState(() => searchQuery = value),
                decoration: const InputDecoration(
                  hintText: 'Search services',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Categories',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              if (categories.isEmpty && categoryViewModel.isLoading)
                const Column(
                  children: [
                    SmartShimmerListTile(),
                    SmartShimmerListTile(),
                    SmartShimmerListTile(),
                  ],
                )
              else if (categories.isEmpty &&
                  categoryViewModel.errorMessage != null)
                FixioEmptyState(
                  icon: Icons.error_outline,
                  title: 'Categories unavailable',
                  message: categoryViewModel.errorMessage!,
                  actionLabel: 'Try again',
                  onAction: categoryViewModel.loadCategories,
                )
              else if (categories.isEmpty)
                const FixioEmptyState(
                  icon: Icons.category_outlined,
                  title: 'No categories yet',
                  message: 'Available service categories will appear here when added.',
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final count = constraints.maxWidth < 360 ? 2 : 3;
                    return AnimationLimiter(
                      child: GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: categories.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: count,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.25,
                        ),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final isSelected =
                              category.title == _selectedCategoryTitle;
                          return AnimationConfiguration.staggeredGrid(
                            position: index,
                            columnCount: count,
                            duration: const Duration(milliseconds: 350),
                            child: ScaleAnimation(
                              child: FadeInAnimation(
                                child: InkWell(
                                  onTap: () => setState(
                                    () =>
                                        _selectedCategoryTitle = category.title,
                                  ),
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFFEAF1FF)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF2563EB)
                                            : const Color(0xFFDDE4EF),
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        CircleAvatar(
                                          radius: 24,
                                          backgroundColor: const Color(
                                            0xFFEAF1FF,
                                          ),
                                          child: Icon(
                                            getCategoryIcon(category.title),
                                            color: const Color(0xFF2563EB),
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          child: Text(
                                            category.title,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              const SizedBox(height: 24),
              if (selectedCategory != null) ...[
                Text(
                  selectedCategory.title,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                ...selectedCategory.subServices
                    .where(
                      (service) =>
                          searchQuery.trim().isEmpty ||
                          service.toLowerCase().contains(
                            searchQuery.toLowerCase(),
                          ),
                    )
                    .map(
                      (service) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          leading: const CircleAvatar(
                            radius: 24,
                            backgroundColor: Color(0xFFEAF1FF),
                            foregroundColor: Color(0xFF2563EB),
                            child: Icon(Icons.handyman_outlined, size: 24),
                          ),
                          title: Text(
                            service,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text('Find a technician'),
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 18,
                          ),
                          onTap: () => searchTechnicians(
                            service,
                            serviceCategory: selectedCategory.title,
                          ),
                        ),
                      ),
                    ),
                if (selectedCategory.subServices.isEmpty)
                  const Text('No specific services listed for this category.'),
              ] else ...[
                for (final category in categories)
                  for (final service in category.subServices)
                    if (searchQuery.trim().isEmpty ||
                        service.toLowerCase().contains(
                          searchQuery.toLowerCase(),
                        ))
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(service),
                          subtitle: const Text('Specialist service'),
                          trailing: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 18,
                          ),
                          onTap: () => searchTechnicians(
                            service,
                            serviceCategory: category.title,
                          ),
                        ),
                      ),
                _buildServiceCatalogue(categories),
              ],
              if (categoryViewModel.errorMessage != null)
                TextButton(
                  onPressed: categoryViewModel.loadCategories,
                  child: const Text('Retry categories'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/technician_directory_profile.dart';
import '../../model/user_model.dart';
import '../../utils/service_id_helper.dart';
import '../../services/location_service.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/favourite_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../../widgets/common/fixio_components.dart';
import '../booking/booking_screen.dart';
import '../technician_profile/technician_profile_screen.dart';

class TechnicianListScreen extends StatefulWidget {
  final String initialQuery;

  const TechnicianListScreen({super.key, this.initialQuery = ''});

  @override
  State<TechnicianListScreen> createState() => _TechnicianListScreenState();
}

class _TechnicianListScreenState extends State<TechnicianListScreen> {
  late final TextEditingController _searchController;
  bool _availableOnly = false;
  String _sortBy = 'Rating';
  double? _maxDistanceKm;
  double? _minimumRating;
  String? _filterServiceId;
  String? _customerId;
  Stream<List<String>>? _favouriteIdsStream;
  late final Future<UserModel?> _accountFuture;
  bool _hasStartedLoading = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _customerId = uid;
    _accountFuture = uid == null
        ? Future<UserModel?>.value()
        : context.read<AuthViewModel>().getUserProfile(uid);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final technicianViewModel = context.watch<TechnicianViewModel>();
    final customerId = _customerId;

    return Scaffold(
      appBar: AppBar(title: const Text('Find Technicians')),
      body: FutureBuilder<UserModel?>(
        future: _accountFuture,
        builder: (context, accountSnapshot) {
          if (accountSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (accountSnapshot.hasError) {
            return const _MessageState(
              icon: Icons.error_outline,
              message: 'Unable to verify this account.',
            );
          }
          if (customerId == null) {
            return const _MessageState(
              icon: Icons.lock_outline,
              message: 'Log in to browse technicians.',
            );
          }
          if (accountSnapshot.data?.isCustomer != true) {
            return const _MessageState(
              icon: Icons.lock_outline,
              message: 'Technician discovery is available to customers.',
            );
          }
          _favouriteIdsStream ??= context
              .read<FavouriteViewModel>()
              .watchFavouriteIds(customerId);
          if (!_hasStartedLoading) {
            _hasStartedLoading = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                context.read<TechnicianViewModel>().loadTechnicians();
              }
            });
          }
          return StreamBuilder<List<String>>(
            stream: _favouriteIdsStream,
            builder: (context, favouriteSnapshot) {
              if (favouriteSnapshot.hasError) {
                return _MessageState(
                  icon: Icons.error_outline,
                  message: 'Unable to load favourites.',
                  details: favouriteSnapshot.error.toString(),
                );
              }
              return _buildResults(
                technicianViewModel,
                customerId,
                favouriteSnapshot.data ?? const [],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildResults(
    TechnicianViewModel viewModel,
    String customerId,
    List<String> favouriteIds,
  ) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (viewModel.errorMessage != null) {
      return _MessageState(
        icon: Icons.error_outline,
        message: 'Unable to load technicians.',
        details: viewModel.errorMessage,
        actionLabel: 'Retry',
        onAction: viewModel.loadTechnicians,
      );
    }

    final query = _searchController.text.trim().toLowerCase();
    final canonicalQuery = ServiceIdHelper.fromName(query);
    final technicians = viewModel.technicians.where((technician) {
      if (!technician.isVerified) {
        return false;
      }
      if (_availableOnly && technician.isAvailable != true) {
        return false;
      }
      if (_filterServiceId != null &&
          !technician.serviceIds.contains(_filterServiceId)) {
        return false;
      }
      if (_maxDistanceKm != null &&
          (technician.distanceKm == null ||
              technician.distanceKm! > _maxDistanceKm!)) {
        return false;
      }
      if (_minimumRating != null &&
          (technician.rating == null || technician.rating! < _minimumRating!)) {
        return false;
      }
      if (query.isEmpty) return true;

      final nameMatches = technician.name.toLowerCase().contains(query);
      final serviceNames = technician.serviceIds.map(
        (id) => ServiceIdHelper.canonicalTradeNames[id] ?? id,
      );
      final serviceMatches = serviceNames.any(
        (name) => name.toLowerCase().contains(query),
      );
      return nameMatches ||
          serviceMatches ||
          technician.serviceIds.contains(canonicalQuery);
    }).toList();

    if (_sortBy == 'Distance') {
      technicians.sort((a, b) {
        final left = a.distanceKm ?? double.infinity;
        final right = b.distanceKm ?? double.infinity;
        return left.compareTo(right);
      });
    } else if (_sortBy == 'Rating') {
      technicians.sort((a, b) {
        final ratingOrder = (b.rating ?? 0).compareTo(a.rating ?? 0);
        return ratingOrder != 0
            ? ratingOrder
            : a.technicianId.compareTo(b.technicianId);
      });
    } else {
      technicians.sort((a, b) {
        final experienceOrder = (b.experienceYears ?? 0).compareTo(
          a.experienceYears ?? 0,
        );
        return experienceOrder != 0
            ? experienceOrder
            : a.technicianId.compareTo(b.technicianId);
      });
    }

    final showLoadMore =
        viewModel.hasMoreTechnicians ||
        viewModel.isLoadingMoreTechnicians ||
        viewModel.loadMoreError != null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by technician or service',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.clear),
                        ),
                  border: const OutlineInputBorder(),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: _openFilters,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Filters'),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final sort = DropdownButton<String>(
                    value: _sortBy,
                    isExpanded: true,
                    items: const ['Rating', 'Experience']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text('Sort by $value'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setState(() => _sortBy = value);
                    },
                  );
                  final availability = SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Available only'),
                    value: _availableOnly,
                    onChanged: (value) =>
                        setState(() => _availableOnly = value),
                  );
                  if (constraints.maxWidth < 360) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [sort, availability],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: sort),
                      const SizedBox(width: 8),
                      Expanded(child: availability),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: technicians.isEmpty
              ? ListView(
                  children: [
                    FixioEmptyState(
                      icon: Icons.search_off,
                      title: query.isEmpty
                          ? 'No technicians available'
                          : 'No matches found',
                      message: query.isEmpty
                          ? 'Verified technicians will appear here when available.'
                          : 'Try a different name, service, or filter.',
                    ),
                    if (showLoadMore) _loadMoreFooter(viewModel),
                  ],
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: technicians.length + (showLoadMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == technicians.length) {
                      return _loadMoreFooter(viewModel);
                    }
                    return _technicianCard(
                      customerId,
                      technicians[index],
                      favouriteIds.contains(technicians[index].technicianId),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _openFilters() async {
    final result = await showModalBottomSheet<_TechnicianFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _TechnicianFiltersSheet(
        initialServiceId: _filterServiceId,
        initialMaxDistance: _maxDistanceKm,
        initialMinimumRating: _minimumRating,
        initialAvailableOnly: _availableOnly,
        initialSortBy: _sortBy,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _filterServiceId = result.serviceId;
      _maxDistanceKm = result.maxDistanceKm;
      _minimumRating = result.minimumRating;
      _availableOnly = result.availableOnly;
      _sortBy = result.sortBy;
    });
    if (result.serviceId != null) {
      final technicianViewModel = context.read<TechnicianViewModel>();
      try {
        final position = await LocationService().getCurrentLocation();
        if (!mounted) return;
        await technicianViewModel.loadRecommendedTechnicians(
          serviceId: result.serviceId!,
          customerLatitude: position.latitude,
          customerLongitude: position.longitude,
        );
      } catch (_) {
        if (!mounted) return;
        await technicianViewModel.loadTechniciansByService(result.serviceId!);
      }
    }
  }

  Widget _loadMoreFooter(TechnicianViewModel viewModel) {
    if (viewModel.isLoadingMoreTechnicians) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (viewModel.loadMoreError != null) {
      return Column(
        children: [
          Text(viewModel.loadMoreError!),
          TextButton(
            onPressed: viewModel.loadMoreTechnicians,
            child: const Text('Retry'),
          ),
        ],
      );
    }
    return Center(
      child: TextButton(
        onPressed: viewModel.loadMoreTechnicians,
        child: const Text('Load more technicians'),
      ),
    );
  }

  Widget _technicianCard(
    String customerId,
    TechnicianDirectoryProfile technician,
    bool isFavourite,
  ) {
    final services = technician.serviceIds
        .map((id) => ServiceIdHelper.canonicalTradeNames[id] ?? id)
        .join(', ');
    final canonicalServiceNames = technician.serviceIds
        .map((id) => ServiceIdHelper.canonicalTradeNames[id])
        .whereType<String>()
        .toList();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Text(
                    technician.name.isEmpty
                        ? '?'
                        : technician.name.substring(0, 1).toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    technician.name.isEmpty
                        ? 'Name unavailable'
                        : technician.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: isFavourite ? 'Remove favourite' : 'Save favourite',
                  onPressed: () =>
                      _toggleFavourite(customerId, technician, isFavourite),
                  icon: Icon(
                    isFavourite ? Icons.favorite : Icons.favorite_border,
                    color: isFavourite ? Colors.red : null,
                  ),
                ),
              ],
            ),
            Text(
              services.isEmpty ? 'Services unavailable' : services,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _Detail(icon: Icons.star, text: technician.ratingSummary),
                _Detail(
                  icon: Icons.work_outline,
                  text: technician.experienceSummary,
                ),
                _Detail(
                  icon: Icons.circle,
                  text: technician.availabilitySummary,
                ),
                _Detail(
                  icon: Icons.handyman_outlined,
                  text: technician.completedJobsSummary,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TechnicianProfileScreen(technician: technician),
                    ),
                  ),
                  child: const Text(
                    'View Profile',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
                FilledButton(
                  onPressed:
                      technician.isAvailable != true ||
                          canonicalServiceNames.isEmpty
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CreateBookingScreen(
                              initialServiceName: canonicalServiceNames.first,
                              preferredTechnicianId: technician.technicianId,
                            ),
                          ),
                        ),
                  child: const Text(
                    'Book Service',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
    bool isFavourite,
  ) async {
    final favouriteViewModel = context.read<FavouriteViewModel>();
    final success = await favouriteViewModel.toggleFavourite(
      customerId,
      technician,
      isFavourite,
    );
    if (!mounted || success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          favouriteViewModel.errorMessage ?? 'Unable to update favourite.',
        ),
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15),
      const SizedBox(width: 4),
      Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
      ),
    ],
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    this.details,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? details;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (details != null) ...[
            const SizedBox(height: 8),
            Text(details!, textAlign: TextAlign.center),
          ],
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    ),
  );
}

class _TechnicianFilters {
  const _TechnicianFilters({
    this.serviceId,
    this.maxDistanceKm,
    this.minimumRating,
    required this.availableOnly,
    required this.sortBy,
  });
  final String? serviceId;
  final double? maxDistanceKm;
  final double? minimumRating;
  final bool availableOnly;
  final String sortBy;
}

class _TechnicianFiltersSheet extends StatefulWidget {
  const _TechnicianFiltersSheet({
    required this.initialServiceId,
    required this.initialMaxDistance,
    required this.initialMinimumRating,
    required this.initialAvailableOnly,
    required this.initialSortBy,
  });
  final String? initialServiceId;
  final double? initialMaxDistance;
  final double? initialMinimumRating;
  final bool initialAvailableOnly;
  final String initialSortBy;

  @override
  State<_TechnicianFiltersSheet> createState() =>
      _TechnicianFiltersSheetState();
}

class _TechnicianFiltersSheetState extends State<_TechnicianFiltersSheet> {
  late String? _serviceId = widget.initialServiceId;
  late double _maxDistance = widget.initialMaxDistance ?? 50;
  late double _minimumRating = widget.initialMinimumRating ?? 0;
  late bool _availableOnly = widget.initialAvailableOnly;
  late String _sortBy = widget.initialSortBy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Filter technicians',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _serviceId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Service'),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('All services'),
                ),
                ...ServiceIdHelper.canonicalTradeNames.entries.map(
                  (entry) => DropdownMenuItem(
                    value: entry.value,
                    child: Text(entry.key),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _serviceId = value),
            ),
            Text('Maximum distance: ${_maxDistance.toStringAsFixed(0)} km'),
            Slider(
              value: _maxDistance,
              min: 5,
              max: 100,
              divisions: 19,
              onChanged: (value) => setState(() => _maxDistance = value),
            ),
            Text('Minimum rating: ${_minimumRating.toStringAsFixed(1)}'),
            Slider(
              value: _minimumRating,
              min: 0,
              max: 5,
              divisions: 10,
              onChanged: (value) => setState(() => _minimumRating = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Available only'),
              value: _availableOnly,
              onChanged: (value) => setState(() => _availableOnly = value),
            ),
            DropdownButtonFormField<String>(
              initialValue: _sortBy,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Sort by'),
              items: const [
                DropdownMenuItem(value: 'Rating', child: Text('Rating')),
                DropdownMenuItem(value: 'Distance', child: Text('Distance')),
                DropdownMenuItem(
                  value: 'Experience',
                  child: Text('Experience'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _sortBy = value);
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      const _TechnicianFilters(
                        availableOnly: false,
                        sortBy: 'Rating',
                      ),
                    ),
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      _TechnicianFilters(
                        serviceId: _serviceId,
                        maxDistanceKm:
                            widget.initialMaxDistance == null &&
                                _maxDistance == 50
                            ? null
                            : _maxDistance,
                        minimumRating: _minimumRating == 0
                            ? null
                            : _minimumRating,
                        availableOnly: _availableOnly,
                        sortBy: _sortBy,
                      ),
                    ),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

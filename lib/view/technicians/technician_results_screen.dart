import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/technician_directory_profile.dart';
import '../../viewmodel/favourite_viewmodel.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../../utils/service_id_helper.dart';
import '../technician_profile/technician_profile_screen.dart';
import '../booking/booking_screen.dart';

class TechnicianResultsScreen extends StatefulWidget {
  final String serviceName;
  final String? serviceId;
  final double customerLatitude;
  final double customerLongitude;
  final VoidCallback? onBookingCreated;

  const TechnicianResultsScreen({
    super.key,
    required this.serviceName,
    this.serviceId,
    required this.customerLatitude,
    required this.customerLongitude,
    this.onBookingCreated,
  });

  @override
  State<TechnicianResultsScreen> createState() =>
      _TechnicianResultsScreenState();
}

class _TechnicianResultsScreenState extends State<TechnicianResultsScreen> {
  String? _customerId;
  Stream<List<String>>? _favouriteIdsStream;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != _customerId) {
      _customerId = uid;
      _favouriteIdsStream = uid == null
          ? null
          : context.read<FavouriteViewModel>().watchFavouriteIds(uid);
    }
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<TechnicianViewModel>().loadRecommendedTechnicians(
        serviceId:
            widget.serviceId ?? ServiceIdHelper.fromName(widget.serviceName),
        customerLatitude: widget.customerLatitude,
        customerLongitude: widget.customerLongitude,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<TechnicianViewModel>();
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(widget.serviceName),
        backgroundColor: theme.colorScheme.surface,
        elevation: 0,
      ),
      body: _customerId == null
          ? _buildBody(viewModel, const [])
          : StreamBuilder<List<String>>(
              stream: _favouriteIdsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Technicians loaded, but favourites could not be read: '
                      '${snapshot.error}',
                    ),
                  );
                }
                return _buildBody(viewModel, snapshot.data ?? const []);
              },
            ),
    );
  }

  Widget _buildBody(TechnicianViewModel viewModel, List<String> favouriteIds) {
    if (viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (viewModel.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(viewModel.errorMessage!),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                context.read<TechnicianViewModel>().loadRecommendedTechnicians(
                  serviceId:
                      widget.serviceId ??
                      ServiceIdHelper.fromName(widget.serviceName),
                  customerLatitude: widget.customerLatitude,
                  customerLongitude: widget.customerLongitude,
                );
              },
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }

    final showLoadMore =
        viewModel.hasMoreTechnicians ||
        viewModel.isLoadingMoreTechnicians ||
        viewModel.loadMoreError != null;
    if (viewModel.technicians.isEmpty) {
      return ListView(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _NearbyRankingNotice(),
                const SizedBox(height: 8),
                Text(
                  viewModel.hasMoreTechnicians
                      ? 'No match yet. Load more to check other technicians.'
                      : 'No available technicians found for this service.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (showLoadMore) _loadMoreFooter(viewModel),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: viewModel.technicians.length + 1 + (showLoadMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == 0) return const _NearbyRankingNotice();
        if (index == viewModel.technicians.length + 1) {
          return _loadMoreFooter(viewModel);
        }
        final technician = viewModel.technicians[index - 1];

        return _buildTechnicianCard(
          technician,
          isFavourite: favouriteIds.contains(technician.technicianId),
        );
      },
    );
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

  Widget _buildTechnicianCard(
    TechnicianDirectoryProfile technician, {
    required bool isFavourite,
  }) {
    final serviceId =
        widget.serviceId ?? ServiceIdHelper.fromName(widget.serviceName);
    final bookingServiceName = ServiceIdHelper.canonicalTradeNames.entries
        .where((entry) => entry.value == serviceId)
        .map((entry) => entry.key)
        .firstOrNull;
    final canBook =
        technician.isAvailable == true && bookingServiceName != null;
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFEAF1FF),
                  child: Text(
                    technician.name.isNotEmpty
                        ? technician.name[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        technician.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            technician.isVerified
                                ? Icons.verified
                                : Icons.info_outline,
                            color: technician.isVerified
                                ? Colors.blue
                                : Colors.grey,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            technician.verificationSummary,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isFavourite
                      ? 'Remove from favourites'
                      : 'Save to favourites',
                  onPressed: _customerId == null
                      ? null
                      : () => _toggleFavourite(technician, isFavourite),
                  icon: Icon(
                    isFavourite ? Icons.favorite : Icons.favorite_border,
                    color: isFavourite ? Colors.red : Colors.grey,
                  ),
                ),
              ],
            ),

            const Divider(height: 24),

            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildInfo(Icons.star, technician.ratingSummary, Colors.orange),
                _buildInfo(
                  Icons.work_outline,
                  technician.experienceSummary,
                  Colors.blue,
                ),
                _buildInfo(
                  Icons.location_on_outlined,
                  technician.distanceKm == null
                      ? 'Distance unavailable'
                      : '${technician.distanceKm!.toStringAsFixed(1)} km',
                  Colors.green,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              technician.completedJobsSummary,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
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
                  onPressed: !canBook
                      ? null
                      : () async {
                          final created = await Navigator.push<bool>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CreateBookingScreen(
                                initialServiceName: bookingServiceName,
                                preferredTechnicianId: technician.technicianId,
                              ),
                            ),
                          );
                          if (created == true) {
                            widget.onBookingCreated?.call();
                          }
                        },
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
    TechnicianDirectoryProfile technician,
    bool isFavourite,
  ) async {
    final customerId = _customerId;
    if (customerId == null) return;
    final viewModel = context.read<FavouriteViewModel>();
    final success = await viewModel.toggleFavourite(
      customerId,
      technician,
      isFavourite,
    );
    if (!mounted || success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(viewModel.errorMessage ?? 'Unable to update favourite.'),
      ),
    );
  }

  Widget _buildInfo(IconData icon, String value, Color color) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _NearbyRankingNotice extends StatelessWidget {
  const _NearbyRankingNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nearby recommendations',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Recommendations use the technicians shown. Load more to see others.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

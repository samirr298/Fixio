import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_shimmer_ui/smart_shimmer_ui.dart';

import '../../model/favourite_technician_entry.dart';
import '../../model/technician_directory_profile.dart';
import '../../model/user_model.dart';
import '../../utils/service_id_helper.dart';
import '../../viewmodel/auth_viewmodel.dart';
import '../../viewmodel/favourite_viewmodel.dart';
import '../../widgets/common/fixio_components.dart';
import '../booking/booking_screen.dart';
import '../technician_profile/technician_profile_screen.dart';

class FavouriteTechniciansScreen extends StatefulWidget {
  const FavouriteTechniciansScreen({super.key});

  @override
  State<FavouriteTechniciansScreen> createState() =>
      _FavouriteTechniciansScreenState();
}

class _FavouriteTechniciansScreenState
    extends State<FavouriteTechniciansScreen> {
  final TextEditingController _searchController = TextEditingController();
  String? _customerId;
  Stream<List<FavouriteTechnicianEntry>>? _favouritesStream;
  late final Future<UserModel?> _accountFuture;

  @override
  void initState() {
    super.initState();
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

  void _retry() {
    final uid = _customerId;
    if (uid == null) return;
    setState(() {
      _favouritesStream = context
          .read<FavouriteViewModel>()
          .watchFavouriteTechnicians(uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final customerId = _customerId;
    return Scaffold(
      appBar: AppBar(title: const Text('Saved Technicians')),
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
              message: 'Log in to view your saved technicians.',
            );
          }
          if (accountSnapshot.data?.isCustomer != true) {
            return const _MessageState(
              icon: Icons.lock_outline,
              message: 'Saved technicians are available to customer accounts.',
            );
          }
          _favouritesStream ??= context
              .read<FavouriteViewModel>()
              .watchFavouriteTechnicians(customerId);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search saved technicians',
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
              ),
              Expanded(
                child: StreamBuilder<List<FavouriteTechnicianEntry>>(
                  stream: _favouritesStream,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return ListView(
                        children: const [
                          SmartShimmerListTile(),
                          SmartShimmerListTile(),
                          SmartShimmerListTile(),
                        ],
                      );
                    }
                    if (snapshot.hasError) {
                      return _MessageState(
                        icon: Icons.error_outline,
                        message: 'Unable to load saved technicians.',
                        actionLabel: 'Retry',
                        onAction: _retry,
                      );
                    }
                    final query = _searchController.text.trim().toLowerCase();
                    final entries = (snapshot.data ?? []).where((entry) {
                      final technician = entry.technician;
                      if (technician == null) {
                        return query.isEmpty ||
                            entry.technicianId.toLowerCase().contains(query);
                      }
                      if (query.isEmpty) return true;
                      final serviceNames = technician.serviceIds
                          .map(
                            (id) =>
                                ServiceIdHelper.canonicalTradeNames[id] ?? id,
                          )
                          .join(' ')
                          .toLowerCase();
                      return technician.name.toLowerCase().contains(query) ||
                          serviceNames.contains(query);
                    }).toList();
                    if (entries.isEmpty) {
                      final hasQuery = query.isNotEmpty;
                      return FixioEmptyState(
                        icon: Icons.favorite_border,
                        title: hasQuery
                            ? 'No matches found'
                            : 'No saved technicians yet',
                        message: hasQuery ? 'Try another name or service.' : 'Save trusted technicians to find them here later.',
                        animationAsset: 'assets/animations/fixio_empty.json',
                        actionLabel: hasQuery ? 'Clear search' : null,
                        onAction: hasQuery
                            ? () {
                                _searchController.clear();
                                setState(() {});
                              }
                            : null,
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final technician = entry.technician;
                        return technician == null
                            ? _unavailableTechnicianCard(
                                customerId,
                                entry.technicianId,
                              )
                            : _technicianCard(customerId, technician);
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _technicianCard(
    String customerId,
    TechnicianDirectoryProfile technician,
  ) {
    final viewModel = context.watch<FavouriteViewModel>();
    final services = technician.serviceIds
        .map((id) => ServiceIdHelper.canonicalTradeNames[id] ?? id)
        .join(', ');
    String? bookingServiceName;
    for (final serviceId in technician.serviceIds) {
      bookingServiceName = ServiceIdHelper.canonicalTradeNames[serviceId];
      if (bookingServiceName != null) break;
    }
    final selectedBookingServiceName = bookingServiceName;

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
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            TechnicianProfileScreen(technician: technician),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          technician.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          services.isEmpty ? 'Services unavailable' : services,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove from favourites',
                  onPressed: viewModel.isLoading
                      ? null
                      : () => _removeFavourite(customerId, technician),
                  icon: const Icon(Icons.favorite, color: Colors.red),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
              ],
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
                  onPressed:
                      technician.isAvailable != true ||
                          selectedBookingServiceName == null
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CreateBookingScreen(
                              initialServiceName: selectedBookingServiceName,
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

  Widget _unavailableTechnicianCard(String customerId, String technicianId) {
    final viewModel = context.watch<FavouriteViewModel>();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.person_off_outlined),
        title: const Text('Technician profile unavailable'),
        subtitle: const Text('Remove this saved profile reference.'),
        trailing: IconButton(
          tooltip: 'Remove unavailable saved technician',
          onPressed: viewModel.isLoading
              ? null
              : () => _removeUnavailableFavourite(customerId, technicianId),
          icon: const Icon(Icons.delete_outline),
        ),
      ),
    );
  }

  Future<void> _removeFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
  ) async {
    final shouldRemove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove favourite?'),
        content: Text('Remove ${technician.name} from your saved technicians?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (shouldRemove != true || !mounted) return;

    final viewModel = context.read<FavouriteViewModel>();
    final success = await viewModel.toggleFavourite(
      customerId,
      technician,
      true,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Technician removed from favourites.'
              : viewModel.errorMessage ?? 'Unable to remove favourite.',
        ),
        backgroundColor: success ? Colors.green : Colors.red,
      ),
    );
  }

  Future<void> _removeUnavailableFavourite(
    String customerId,
    String technicianId,
  ) async {
    final viewModel = context.read<FavouriteViewModel>();
    final success = await viewModel.removeFavourite(customerId, technicianId);
    if (!mounted || success) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(viewModel.errorMessage ?? 'Unable to remove favourite.'),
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
      Text(text, style: Theme.of(context).textTheme.bodyMedium),
    ],
  );
}

class _MessageState extends StatelessWidget {
  const _MessageState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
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
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    ),
  );
}

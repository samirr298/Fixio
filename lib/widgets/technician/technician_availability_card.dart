import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_shimmer_ui/smart_shimmer_ui.dart';

import '../../model/technician_model.dart';
import '../../viewmodel/technician_viewmodel.dart';

class TechnicianAvailabilityCard extends StatelessWidget {
  const TechnicianAvailabilityCard({super.key, required this.technicianId});

  final String technicianId;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<TechnicianViewModel>();
    return StreamBuilder<Technician?>(
      stream: viewModel.watchTechnicianProfile(technicianId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.error_outline),
              title: Text('Availability could not be loaded.'),
            ),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: SmartShimmerListTile(
              showAvatar: true,
              lines: 2,
              contentPadding: EdgeInsets.all(16),
            ),
          );
        }
        final technician = snapshot.data;
        if (technician == null) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Technician profile is unavailable.'),
            ),
          );
        }

        final hasActiveEmergency =
            technician.activeEmergencyRequestId?.trim().isNotEmpty == true;
        return Card(
          child: SwitchListTile(
            secondary: Icon(
              technician.isAvailable
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: technician.isAvailable ? Colors.green : Colors.grey,
            ),
            title: Text(
              technician.isAvailable ? 'Available for work' : 'Not available',
            ),
            subtitle: Text(
              hasActiveEmergency
                  ? 'Availability is locked while an emergency is active.'
                  : 'Customers can discover you while you are available.',
            ),
            value: technician.isAvailable,
            onChanged: hasActiveEmergency || viewModel.isSavingHours
                ? null
                : (value) async {
                    final saved = await viewModel.saveWorkingHours(
                      uid: technicianId,
                      hours: technician.workingHours,
                      availability: value,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          saved
                              ? 'Availability updated.'
                              : viewModel.errorMessage ??
                                    'Unable to update availability.',
                        ),
                      ),
                    );
                  },
          ),
        );
      },
    );
  }
}

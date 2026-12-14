
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/technician_model.dart';
import '../../viewmodel/technician_viewmodel.dart';
import '../../algorithms/technician_recommendation_algorithm.dart';
import '../../utils/service_id_helper.dart';

class TechnicianResultsScreen extends StatefulWidget {
  final String serviceName;
  final double customerLatitude;
  final double customerLongitude;

  const TechnicianResultsScreen({
    super.key,
    required this.serviceName,
    required this.customerLatitude,
    required this.customerLongitude,
  });

  @override
  State<TechnicianResultsScreen> createState() =>
      _TechnicianResultsScreenState();
}

class _TechnicianResultsScreenState
    extends State<TechnicianResultsScreen> {

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<TechnicianViewModel>().loadRecommendedTechnicians(
        serviceId: ServiceIdHelper.fromName(widget.serviceName),
        customerLatitude: widget.customerLatitude,
        customerLongitude: widget.customerLongitude,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<TechnicianViewModel>();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          widget.serviceName,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: _buildBody(viewModel),
    );
  }

  Widget _buildBody(TechnicianViewModel viewModel) {
    if (viewModel.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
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
                context.read<TechnicianViewModel>()
                    .loadRecommendedTechnicians(
                  serviceId: ServiceIdHelper.fromName(widget.serviceName),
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

    if (viewModel.technicians.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No verified and available technicians found for this service.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: viewModel.technicians.length,
      itemBuilder: (context, index) {
        final technician = viewModel.technicians[index];

        return _buildTechnicianCard(technician, index);
      },
    );
  }

  Widget _buildTechnicianCard(Technician technician, int index) {
    final distance =
    TechnicianRecommendationAlgorithm.calculateDistance(
      customerLatitude: widget.customerLatitude,
      customerLongitude: widget.customerLongitude,
      technicianLatitude: technician.latitude,
      technicianLongitude: technician.longitude,
    );

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFD6DFF0)),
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
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.verified,
                            color: Colors.blue,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'Verified technician',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (index == 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF1FF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Top match',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.blue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),

            const Divider(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildInfo(
                  Icons.star,
                  technician.rating.toStringAsFixed(1),
                  Colors.orange,
                ),
                _buildInfo(
                  Icons.work_outline,
                  '${technician.experienceYears} years',
                  Colors.blue,
                ),
                _buildInfo(
                  Icons.location_on_outlined,
                  '${distance.toStringAsFixed(1)} km',
                  Colors.green,
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              '${technician.completedJobs} completed jobs',
              style: const TextStyle(
                fontSize: 11,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfo(IconData icon, String value, Color color) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

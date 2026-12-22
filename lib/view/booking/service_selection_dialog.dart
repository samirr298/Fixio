import 'package:flutter/material.dart';

import '../../model/service_model.dart';
import '../../utils/service_catalogue.dart';

Future<String?> showCanonicalServiceSelectionDialog(
  BuildContext context, {
  required List<Service> services,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.72,
      child: _ServiceSelectionSheet(
        services: ServiceCatalogue.activeCanonicalServices(services),
      ),
    ),
  );
}

class _ServiceSelectionSheet extends StatefulWidget {
  const _ServiceSelectionSheet({required this.services});

  final List<Service> services;

  @override
  State<_ServiceSelectionSheet> createState() =>
      _ServiceSelectionSheetState();
}

class _ServiceSelectionSheetState extends State<_ServiceSelectionSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final services = widget.services.where(
      (service) =>
          service.title.toLowerCase().contains(_query.toLowerCase()),
    ).toList();
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Select a service',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Search or choose from the available services.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          TextField(
            autofocus: false,
            onChanged: (value) =>
                setState(() => _query = value.trim()),
            decoration: const InputDecoration(
              hintText: 'Search services',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: services.isEmpty
                ? const Center(child: Text('No matching active services.'))
                : ListView.builder(
                    itemCount: services.length,
                    itemBuilder: (context, index) {
                      final service = services[index];
                      return ListTile(
                        title: Text(service.title),
                        onTap: () => Navigator.pop(context, service.title),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../model/service_model.dart';
import '../../utils/service_id_helper.dart';

Future<String?> showCanonicalServiceSelectionDialog(
  BuildContext context, {
  required List<Service> services,
}) {
  final canonicalServices = <String, Service>{};
  for (final service in services) {
    final id = service.canonicalId;
    if (service.isActive &&
        ServiceIdHelper.canonicalTradeIds.contains(id) &&
        !canonicalServices.containsKey(id)) {
      canonicalServices[id] = service;
    }
  }

  return showDialog<String>(
    context: context,
    builder: (dialogContext) => _ServiceSelectionDialog(
      services: canonicalServices.values.toList()
        ..sort((a, b) => a.title.compareTo(b.title)),
    ),
  );
}

class _ServiceSelectionDialog extends StatefulWidget {
  const _ServiceSelectionDialog({required this.services});

  final List<Service> services;

  @override
  State<_ServiceSelectionDialog> createState() =>
      _ServiceSelectionDialogState();
}

class _ServiceSelectionDialogState extends State<_ServiceSelectionDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final services = widget.services
        .where(
          (service) =>
              service.title.toLowerCase().contains(_query.toLowerCase()),
        )
        .toList();

    return AlertDialog(
      title: const Text('Select a service'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              autofocus: true,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: const InputDecoration(
                hintText: 'Search services',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 280,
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
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

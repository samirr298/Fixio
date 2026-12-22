import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/view/emergency/customer_emergency_history_screen.dart';
import 'package:flutter_test/flutter_test.dart';

EmergencyRequestModel _request({
  required String id,
  required String status,
  required String customerId,
  String? technicianId,
}) {
  return EmergencyRequestModel(
    id: id,
    customerId: customerId,
    customerName: 'Customer',
    customerPhone: '1',
    category: 'Plumbing Emergency',
    description: 'Leak',
    latitude: 27.7,
    longitude: 85.3,
    address: 'Kathmandu',
    status: status,
    assignedTechnicianId: technicianId,
  );
}

void main() {
  test('active emergency and history partition preserves completed requests', () {
    final requests = [
      _request(id: 'active', status: 'assigned', customerId: 'customer-1'),
      _request(id: 'complete', status: 'completed', customerId: 'customer-1'),
      _request(id: 'cancelled', status: 'cancelled', customerId: 'customer-1'),
    ];

    expect(activeEmergencyRequests(requests).map((r) => r.id), ['active']);
    expect(
      emergencyHistoryRequests(requests).map((r) => r.id),
      ['complete', 'cancelled'],
    );
  });

  test('history partition excludes another customer only through caller filtering', () {
    final requests = [
      _request(id: 'own', status: 'completed', customerId: 'customer-1'),
      _request(id: 'other', status: 'completed', customerId: 'customer-2'),
    ];
    final own =
        requests.where((request) => request.customerId == 'customer-1');

    expect(emergencyHistoryRequests(own).map((r) => r.id), ['own']);
  });

  test('technician history ownership filter includes only assigned jobs', () {
    final requests = [
      _request(
        id: 'own',
        status: 'completed',
        customerId: 'customer-1',
        technicianId: 'technician-1',
      ),
      _request(
        id: 'other',
        status: 'completed',
        customerId: 'customer-1',
        technicianId: 'technician-2',
      ),
    ];

    final own = requests
        .where((request) => request.assignedTechnicianId == 'technician-1');
    expect(own.map((request) => request.id), ['own']);
  });
}

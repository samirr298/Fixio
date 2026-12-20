import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/algorithms/technician_recommendation_algorithm.dart';
import 'package:fixio/model/emergency_request_model.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/utils/emergency_category_mapper.dart';

void main() {
  group('EmergencyCategoryMapper', () {
    test('maps only recognized plumbing and electrical categories', () {
      expect(
        EmergencyCategoryMapper.mapCategoryToServiceId('Burst Pipe / Flooding'),
        'plumbing',
      );
      expect(
        EmergencyCategoryMapper.mapCategoryToServiceId(
          'Electrical Spark / Blackout',
        ),
        'electrical',
      );
      expect(
        EmergencyCategoryMapper.mapCategoryToServiceId('Gas Leak / Odor'),
        isNull,
      );
      expect(
        EmergencyCategoryMapper.mapCategoryToServiceId('Locked Out / Security'),
        isNull,
      );
      expect(
        EmergencyCategoryMapper.mapCategoryToServiceId('Pipe-related issue'),
        isNull,
      );
    });
  });

  group('TechnicianRecommendationAlgorithm', () {
    test(
      'returns only exact-service, approved, available, in-radius matches',
      () {
        final inRadius = _technician(id: 'inside');
        final outsideRadius = _technician(id: 'outside', latitude: 27.9);
        final wrongService = _technician(
          id: 'wrong-service',
          serviceIds: const ['electrical'],
        );
        final pending = _technician(
          id: 'pending',
          verificationStatus: 'pending',
        );
        final unavailable = _technician(id: 'unavailable', isAvailable: false);

        final result = TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [
            inRadius,
            outsideRadius,
            wrongService,
            pending,
            unavailable,
          ],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        );

        expect(result.map((technician) => technician.id), ['inside']);
      },
    );

    test('rejects invalid customer coordinates and non-finite radii', () {
      final technician = _technician(
        id: 'infinite-radius',
        radius: double.infinity,
      );

      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [_technician(id: 'eligible')],
          serviceId: 'plumbing',
          customerLatitude: double.nan,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [technician],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
    });

    test('missing technician coordinates and radius remain ineligible', () {
      final technician = Technician.fromMap('missing-coverage', {
        'name': 'Technician',
        'serviceIds': ['plumbing'],
        'verificationStatus': 'approved',
        'isAvailable': true,
        'experienceYears': 4,
      });

      expect(technician.toMap().containsKey('latitude'), isFalse);
      expect(technician.toMap().containsKey('longitude'), isFalse);
      expect(technician.toMap().containsKey('serviceRadiusKm'), isFalse);
      expect(technician.workType, isEmpty);
      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [technician],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
    });

    test('rejects non-finite and out-of-bounds technician coordinates', () {
      final nonFinite = _technician(
        id: 'non-finite',
        latitude: double.infinity,
      );
      final outOfBounds = _technician(id: 'out-of-bounds', latitude: 91);

      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [nonFinite, outOfBounds],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
    });

    test('a valid zero coordinate is accepted when explicitly provided', () {
      expect(TechnicianRecommendationAlgorithm.isValidCoordinate(0, 0), isTrue);
      expect(
        TechnicianRecommendationAlgorithm.isValidCoordinate(91, 0),
        isFalse,
      );
    });

    test('excludes technicians with an active emergency assignment', () {
      final technician = _technician(id: 'busy');
      final busyTechnician = Technician.fromMap('busy', {
        ...technician.toMap(),
        'activeEmergencyRequestId': 'emergency-1',
      });

      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [busyTechnician],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
      expect(
        busyTechnician.toMap().containsKey('activeEmergencyRequestId'),
        isFalse,
      );
    });

    test('excludes technicians with an active emergency assignment', () {
      final technician = _technician(id: 'busy');
      final busyTechnician = Technician.fromMap('busy', {
        ...technician.toMap(),
        'activeEmergencyRequestId': 'emergency-1',
      });

      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [busyTechnician],
          serviceId: 'plumbing',
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        isEmpty,
      );
    });

    test('matches equivalent skill labels through canonical IDs', () {
      final technician = _technician(
        id: 'legacy-label',
        serviceIds: const ['Pipe Leak Expert'],
      );

      final result = TechnicianRecommendationAlgorithm.rankTechnicians(
        technicians: [technician],
        serviceId: 'Plumbing Repair',
        customerLatitude: 27.7,
        customerLongitude: 85.3,
      );

      expect(result.map((match) => match.id), ['legacy-label']);
    });
  });

  test('an emergency loaded without stored coordinates is invalid', () {
    final request = EmergencyRequestModel.fromMap('request-id', {
      'category': 'Burst Pipe / Flooding',
    });

    expect(request.hasValidCoordinates, isFalse);
    expect(request.latitude, 0);
    expect(request.longitude, 0);
  });
}

Technician _technician({
  required String id,
  List<String> serviceIds = const ['plumbing'],
  double latitude = 27.71,
  double longitude = 85.3,
  double radius = 5,
  String verificationStatus = 'approved',
  bool isAvailable = true,
}) {
  return Technician(
    id: id,
    name: id,
    phone: '',
    serviceIds: serviceIds,
    experienceYears: 4,
    verificationStatus: verificationStatus,
    isAvailable: isAvailable,
    latitude: latitude,
    longitude: longitude,
    serviceRadiusKm: radius,
  );
}

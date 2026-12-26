import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/service_model.dart';
import 'package:fixio/model/technician_directory_profile.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/services/service_firestore_service.dart';
import 'package:fixio/algorithms/technician_recommendation_algorithm.dart';
import 'package:fixio/utils/emergency_category_mapper.dart';
import 'package:fixio/utils/service_catalogue.dart';
import 'package:fixio/utils/service_id_helper.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';

void main() {
  group('ServiceIdHelper', () {
    test('normalizes canonical trades and common skill labels', () {
      const expectedIds = {
        ' Plumbing ': 'plumbing',
        'ELECTRICAL': 'electrical',
        'Heating & AC': 'heating_ac',
        ' Appliances ': 'appliances',
        'Carpentry': 'carpentry',
        'Painting': 'painting',
        'Plumbing Repair': 'plumbing',
        'Pipe Leak Expert': 'plumbing',
        'Water Heater': 'plumbing',
        'Electrical Wiring': 'electrical',
        'Circuit Breaker': 'electrical',
        'plumbing--repair': 'plumbing',
      };

      for (final entry in expectedIds.entries) {
        expect(ServiceIdHelper.fromName(entry.key), entry.value);
        expect(ServiceIdHelper.isValidServiceId(entry.value), isTrue);
      }

      expect(ServiceIdHelper.fromName(' & -- '), isEmpty);
      expect(ServiceIdHelper.isValidServiceId(''), isFalse);
      expect(ServiceIdHelper.isValidServiceId('invalid__id'), isFalse);
    });

    test(
      'canonicalizes known legacy profile IDs and drops unsupported IDs',
      () {
        expect(
          ServiceIdHelper.canonicalizeTradeIds([
            'Electrical Repair',
            'electrical',
            'legacy-service',
            'Pipe Leak Expert',
          ]),
          ['electrical', 'plumbing'],
        );
      },
    );

    test('registration trade labels produce canonical profile IDs', () {
      const registrationTrades = {
        'Plumbing': 'plumbing',
        'Electrical': 'electrical',
        'Heating & AC': 'heating_ac',
        'Appliances': 'appliances',
        'Carpentry': 'carpentry',
        'Painting': 'painting',
      };

      for (final entry in registrationTrades.entries) {
        expect(ServiceIdHelper.fromName(entry.key), entry.value);
        expect(
          ServiceIdHelper.fromSkillLabel(entry.key, serviceCategory: entry.key),
          entry.value,
        );
      }
    });

    test('plumbing sub-service labels search using the parent trade ID', () {
      for (final label in ['Tap Repair', 'Basin Repair', 'Pipe']) {
        expect(
          ServiceIdHelper.fromSkillLabel(label, serviceCategory: 'Plumbing'),
          'plumbing',
        );
      }
    });
  });

  test('active catalogue exposes one service for each canonical trade', () {
    final services = [
      Service(
        id: 'legacy-electrical-id',
        title: 'Electrical Repair',
        categoryId: 'category-id',
        isActive: true,
      ),
      for (final entry in ServiceIdHelper.canonicalTradeNames.entries)
        Service(
          id: entry.value,
          title: entry.key,
          categoryId: 'category-id',
          isActive: true,
        ),
      Service(
        id: 'inactive-service',
        title: 'Plumbing',
        categoryId: 'category-id',
        isActive: false,
      ),
      Service(
        id: 'unsupported-service',
        title: 'General Repair',
        categoryId: 'category-id',
        isActive: true,
      ),
    ];

    final catalogue = ServiceCatalogue.activeCanonicalServices(services);

    expect(
      catalogue.map((service) => service.id),
      ServiceIdHelper.canonicalTradeNames.values,
    );
    expect(
      catalogue.map((service) => service.canonicalId).toSet(),
      ServiceIdHelper.canonicalTradeIds,
    );
  });

  test('technician discovery matches every canonical trade ID exactly', () {
    for (final serviceId in ServiceIdHelper.canonicalTradeNames.values) {
      final matches = TechnicianRecommendationAlgorithm.rankTechnicians(
        technicians: [
          _technician(serviceIds: [serviceId]),
        ],
        serviceId: serviceId,
        customerLatitude: 27.7,
        customerLongitude: 85.3,
      );

      expect(matches, hasLength(1), reason: serviceId);
      expect(
        TechnicianRecommendationAlgorithm.rankTechnicians(
          technicians: [
            _technician(serviceIds: ['plumbing']),
          ],
          serviceId: serviceId,
          customerLatitude: 27.7,
          customerLongitude: 85.3,
        ),
        serviceId == 'plumbing' ? hasLength(1) : isEmpty,
        reason: serviceId,
      );
    }
  });

  test('service model canonical ID is based on its display title', () {
    final service = Service(
      id: 'legacy-random-id',
      title: 'Heating & AC',
      categoryId: 'legacy-category-id',
      isActive: true,
    );

    expect(service.canonicalId, 'heating_ac');
    expect(service.categoryId, 'legacy-category-id');
  });

  test(
    'service creation uses canonical IDs and does not overwrite duplicates',
    () async {
      final firestore = FakeFirebaseFirestore();
      final serviceStore = ServiceFirestoreService(firestore: firestore);

      final firstId = await serviceStore.addService(
        Service(
          id: 'unused-id',
          title: 'Plumbing',
          categoryId: 'existing-category-id',
          isActive: true,
        ),
      );
      final duplicateId = await serviceStore.addService(
        Service(
          id: 'another-unused-id',
          title: 'Plumbing Repair',
          categoryId: 'different-category-id',
          isActive: false,
        ),
      );

      final documents = await firestore.collection('services').get();
      final canonicalDocument = await firestore
          .collection('services')
          .doc('plumbing')
          .get();

      expect(firstId, 'plumbing');
      expect(duplicateId, 'plumbing');
      expect(documents.docs, hasLength(1));
      expect(canonicalDocument.data()?['categoryId'], 'existing-category-id');
      expect(canonicalDocument.data()?['isActive'], isTrue);
      expect(await serviceStore.getServiceById(' Plumbing '), isNotNull);
    },
  );

  test('legacy service duplicates are not copied or overwritten', () async {
    final firestore = FakeFirebaseFirestore();
    final serviceStore = ServiceFirestoreService(firestore: firestore);
    await firestore.collection('services').doc('old-random-id').set({
      'title': 'Plumbing',
      'categoryId': 'category-id',
      'isActive': true,
    });

    await expectLater(
      serviceStore.addService(
        Service(
          id: 'ignored',
          title: 'Plumbing',
          categoryId: 'category-id',
          isActive: true,
        ),
      ),
      throwsA(isA<StateError>()),
    );

    final documents = await firestore.collection('services').get();
    expect(documents.docs.map((document) => document.id), ['old-random-id']);
    expect(documents.docs.single.data()['categoryId'], 'category-id');
  });

  test(
    'invalid service titles are rejected before creating a document',
    () async {
      final firestore = FakeFirebaseFirestore();
      final serviceStore = ServiceFirestoreService(firestore: firestore);

      await expectLater(
        serviceStore.addService(
          Service(
            id: '',
            title: ' & -- ',
            categoryId: 'category-id',
            isActive: true,
          ),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect((await firestore.collection('services').get()).docs, isEmpty);
    },
  );

  test('emergency categories use the canonical service IDs', () {
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Burst Pipe / Flooding'),
      ServiceIdHelper.fromName('Plumbing'),
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId(
        'Electrical Spark / Blackout',
      ),
      ServiceIdHelper.fromName('Electrical'),
    );
    expect(
      EmergencyCategoryMapper.mapCategoryToServiceId('Gas Leak / Odor'),
      isNull,
    );
  });

  test('booking serialization stores a canonical service ID', () {
    final booking = BookingModel(
      id: 'booking-id',
      customerId: 'customer-id',
      customerName: 'Customer',
      customerPhone: '',
      serviceId: ServiceIdHelper.fromName('Plumbing'),
      serviceName: 'Plumbing',
      serviceTitle: 'Plumbing',
      category: 'Plumbing',
      description: '',
      address: '',
      appointmentDate: DateTime(2026, 12, 21),
      appointmentTime: '10:00 AM',
    );

    expect(booking.toMap()['serviceId'], 'plumbing');
    expect(booking.toMap()['serviceName'], 'Plumbing');
    expect(booking.toMap()['serviceTitle'], 'Plumbing');
  });

  test('booking serialization rejects noncanonical service IDs', () {
    final booking = BookingModel(
      id: 'booking-id',
      customerId: 'customer-id',
      customerName: 'Customer',
      customerPhone: '',
      serviceId: 'general_repair',
      serviceName: 'General Repair',
      serviceTitle: 'General Repair',
      category: 'General',
      description: '',
      address: '',
      appointmentDate: DateTime(2026, 12, 21),
      appointmentTime: '10:00 AM',
    );

    expect(booking.toMap, throwsArgumentError);
  });

  test('technician skill updates normalize and merge canonical IDs', () async {
    final repository = _InMemoryTechnicianRepository(
      _technician(serviceIds: ['electrical', 'legacy-skill', 'legacy-skill']),
    );
    final viewModel = TechnicianViewModel(technicianRepository: repository);

    final saved = await viewModel.addTechnicianSkills(
      uid: 'technician-id',
      skillLabels: ['Pipe Leak Expert', 'Water Heater'],
      serviceCategory: 'Plumbing & Drainage',
    );

    expect(saved, isTrue);
    expect(repository.profile!.serviceIds, ['electrical', 'plumbing']);
    expect(
      repository.lastUpdatedData,
      containsPair('serviceIds', ['electrical', 'plumbing']),
    );
    expect(repository.profile!.name, 'Technician');
    expect(repository.profile!.verificationStatus, 'approved');
  });

  test(
    'saving technician services replaces skills with selected canonical IDs',
    () async {
      final repository = _InMemoryTechnicianRepository(
        _technician(serviceIds: ['plumbing', 'legacy-skill']),
      );
      final viewModel = TechnicianViewModel(technicianRepository: repository);

      final saved = await viewModel.saveTechnicianServiceIds(
        uid: 'technician-id',
        serviceIds: [' Electrical ', 'unsupported-service', 'electrical'],
      );

      expect(saved, isTrue);
      expect(repository.profile!.serviceIds, ['electrical']);
      expect(
        repository.lastUpdatedData,
        containsPair('serviceIds', ['electrical']),
      );
      expect(repository.profile!.name, 'Technician');
      expect(repository.profile!.verificationStatus, 'approved');
    },
  );

  test('saving technician services rejects an empty selection', () async {
    final repository = _InMemoryTechnicianRepository(
      _technician(serviceIds: ['plumbing']),
    );
    final viewModel = TechnicianViewModel(technicianRepository: repository);

    final saved = await viewModel.saveTechnicianServiceIds(
      uid: 'technician-id',
      serviceIds: ['unsupported-service'],
    );

    expect(saved, isFalse);
    expect(repository.lastUpdatedData, isNull);
    expect(repository.profile!.serviceIds, ['plumbing']);
  });

  test('custom skill labels use the selected canonical trade ID', () {
    expect(
      ServiceIdHelper.fromSkillLabel(
        'Custom electrical diagnostics',
        serviceCategory: 'Electrical Repair',
      ),
      'electrical',
    );
    expect(
      ServiceIdHelper.fromSkillLabel(
        'Custom skill',
        serviceCategory: 'Unknown category',
      ),
      isEmpty,
    );
  });
}

Technician _technician({required List<String> serviceIds}) {
  return Technician(
    id: 'technician-id',
    name: 'Technician',
    phone: '',
    serviceIds: serviceIds,
    experienceYears: 5,
    verificationStatus: 'approved',
    isAvailable: true,
    latitude: 27.7,
    longitude: 85.3,
    serviceRadiusKm: 10,
  );
}

class _InMemoryTechnicianRepository implements TechnicianRepository {
  _InMemoryTechnicianRepository(this.profile);

  Technician? profile;
  Map<String, dynamic>? lastUpdatedData;

  @override
  Future<Technician?> getTechnicianById(String uid) async => profile;

  @override
  Future<void> updateTechnicianProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {
    lastUpdatedData = data;
    profile = profile!.copyWithServiceIds(
      List<String>.from(data['serviceIds'] as Iterable),
    );
  }

  @override
  Future<void> saveTechnicianProfile(Technician technician) async {
    profile = technician;
  }

  @override
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  }) async {}

  @override
  Stream<Technician?> watchTechnicianProfile(String uid) =>
      Stream.value(profile);

  @override
  Future<TechnicianDirectoryPage> discoverTechnicians({
    String? serviceId,
    List<String>? technicianIds,
    double? latitude,
    double? longitude,
    int pageSize = 20,
    String? cursor,
  }) async => const TechnicianDirectoryPage(
    technicians: [],
    nextCursor: null,
    hasMore: false,
  );

  @override
  Future<AssignedTechnicianProfile> getAssignedTechnicianProfile({
    required String technicianId,
    String? bookingId,
    String? emergencyRequestId,
  }) async => throw UnimplementedError();

  @override
  Future<void> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  }) async {}

  @override
  Future<void> saveServicePricing({
    required String uid,
    required double hourlyRate,
    required double calloutFee,
    required Map<String, double> serviceRates,
  }) async {}
}

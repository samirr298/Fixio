import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/model/technician_directory_profile.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/repository/technician_repository_impl.dart';
import 'package:fixio/services/technician_firestore_service.dart';
import 'package:fixio/view/technician/technician_registration_screen.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';

void main() {
  test(
    'valid registration writes a profile under the authenticated UID',
    () async {
      final firestore = FakeFirebaseFirestore();
      final viewModel = TechnicianViewModel(
        technicianRepository: TechnicianRepositoryImpl(
          TechnicianFirestoreService(
            firestore: firestore,
            currentUserId: () => 'tech-1',
          ),
        ),
      );

      final saved = await viewModel.saveTechnicianProfile(_validTechnician());

      final document = await firestore
          .collection('technicians')
          .doc('tech-1')
          .get();
      expect(saved, isTrue);
      expect(document.data()?['uid'], 'tech-1');
      expect(document.data()?['experienceYears'], 6);
      expect(document.data()?['serviceIds'], ['plumbing']);
    },
  );

  test(
    'technician profile writes require the authenticated technician',
    () async {
      final service = TechnicianFirestoreService(
        firestore: FakeFirebaseFirestore(),
        currentUserId: () => 'tech-1',
      );

      await expectLater(
        service.saveWorkingHours(
          uid: 'tech-2',
          workingHours: const {},
          isAvailable: true,
        ),
        throwsStateError,
      );
      await expectLater(
        service.updateTechnicianProfile('tech-2', {'name': 'Other'}),
        throwsStateError,
      );
      await expectLater(
        service.updateServiceCoverage(
          uid: 'tech-2',
          latitude: 27.7,
          longitude: 85.3,
          location: 'Service area',
          serviceRadiusKm: 5,
        ),
        throwsStateError,
      );
    },
  );

  test('registration validation rejects missing required fields', () {
    expect(
      () => _validTechnician(name: '').validateForRegistration(),
      throwsArgumentError,
    );
    expect(
      () => _validTechnician(phone: '').validateForRegistration(),
      throwsArgumentError,
    );
    expect(
      () => _validTechnician(serviceIds: []).validateForRegistration(),
      throwsArgumentError,
    );
    expect(
      () => _validTechnician(experienceYears: -1).validateForRegistration(),
      throwsArgumentError,
    );
  });

  testWidgets('registration requires explicit terms acceptance', (
    tester,
  ) async {
    final repository = _MemoryTechnicianRepository();
    final viewModel = TechnicianViewModel(technicianRepository: repository);
    await tester.pumpWidget(
      ChangeNotifierProvider<TechnicianViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: TechnicianRegistrationScreen(auth: _FakeFirebaseAuth()),
        ),
      ),
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Taylor Technician');
    await tester.enterText(fields.at(1), '5551234567');
    await tester.ensureVisible(fields.at(2));
    await tester.enterText(fields.at(2), '6');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    final submitButton = find.ancestor(
      of: find.text('Save & Complete Onboarding'),
      matching: find.byType(ElevatedButton),
    );
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(
      find.text('You must agree to Fixio Technician Terms.'),
      findsOneWidget,
    );
    expect(repository.savedProfiles, isEmpty);
  });

  testWidgets('registration rejects missing required fields', (tester) async {
    final repository = _MemoryTechnicianRepository();
    await tester.pumpWidget(
      ChangeNotifierProvider<TechnicianViewModel>.value(
        value: TechnicianViewModel(technicianRepository: repository),
        child: MaterialApp(
          home: TechnicianRegistrationScreen(auth: _FakeFirebaseAuth()),
        ),
      ),
    );

    final submitButton = find.ancestor(
      of: find.text('Save & Complete Onboarding'),
      matching: find.byType(ElevatedButton),
    );
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Full legal name is required.'), findsOneWidget);
    expect(find.text('Mobile phone number is required.'), findsOneWidget);
    expect(find.text('Enter your actual years of experience.'), findsOneWidget);
    expect(repository.savedProfiles, isEmpty);
  });

  test(
    're-registering updates the UID profile without creating a duplicate',
    () async {
      final firestore = FakeFirebaseFirestore();
      final service = TechnicianFirestoreService(
        firestore: firestore,
        currentUserId: () => 'tech-1',
      );
      final createdAt = Timestamp.fromDate(DateTime(2020, 1, 1));
      await firestore.collection('technicians').doc('tech-1').set({
        'uid': 'tech-1',
        'name': 'Old Name',
        'phone': 'old-phone',
        'serviceIds': ['Electrical Repair', 'legacy-service'],
        'workType': 'Independent Contractor',
        'location': 'Lalitpur',
        'experienceYears': 2,
        'rating': 4.8,
        'reviewCount': 12,
        'completedJobs': 20,
        'verificationStatus': 'approved',
        'isAvailable': true,
        'workingHours': {
          'monday': {'enabled': true},
        },
        'createdAt': createdAt,
        'customProfileField': 'preserve me',
      });

      await service.saveTechnicianProfile(
        _validTechnician(
          name: 'Updated Name',
          phone: '5551234567',
          serviceIds: ['plumbing'],
        ),
      );

      final documents = await firestore.collection('technicians').get();
      final profile = documents.docs.single.data();
      expect(documents.docs, hasLength(1));
      expect(profile['name'], 'Updated Name');
      expect(profile['serviceIds'], ['electrical', 'plumbing']);
      expect(profile['rating'], 4.8);
      expect(profile['reviewCount'], 12);
      expect(profile['completedJobs'], 20);
      expect(profile['verificationStatus'], 'approved');
      expect(profile['isAvailable'], isTrue);
      expect(profile['workingHours'], {
        'monday': {'enabled': true},
      });
      expect(profile['createdAt'], createdAt);
      expect(profile['customProfileField'], 'preserve me');
    },
  );

  test('Firestore save failures are reported without success', () async {
    final viewModel = TechnicianViewModel(
      technicianRepository: _FailingTechnicianRepository(),
    );

    final saved = await viewModel.saveTechnicianProfile(_validTechnician());

    expect(saved, isFalse);
    expect(viewModel.errorMessage, contains('Firestore unavailable'));
    expect(viewModel.currentTechnicianProfile, isNull);
  });
}

Technician _validTechnician({
  String name = 'Taylor Technician',
  String phone = '5551234567',
  List<String> serviceIds = const ['plumbing'],
  int experienceYears = 6,
}) => Technician(
  id: 'tech-1',
  name: name,
  phone: phone,
  serviceIds: serviceIds,
  workType: 'Independent Contractor',
  location: 'Kathmandu Valley',
  experienceYears: experienceYears,
);

class _FakeFirebaseAuth implements FirebaseAuth {
  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryTechnicianRepository implements TechnicianRepository {
  final List<Technician> savedProfiles = [];

  @override
  Future<void> saveTechnicianProfile(Technician technician) async {
    savedProfiles.add(technician);
  }

  @override
  Future<Technician?> getTechnicianById(String uid) async => null;

  @override
  Stream<Technician?> watchTechnicianProfile(String uid) =>
      const Stream.empty();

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
  Future<void> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> workingHours,
    required bool isAvailable,
  }) async {}

  @override
  Future<void> updateTechnicianProfile(
    String uid,
    Map<String, dynamic> data,
  ) async {}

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

class _FailingTechnicianRepository extends _MemoryTechnicianRepository {
  @override
  Future<void> saveTechnicianProfile(Technician technician) async {
    throw StateError('Firestore unavailable');
  }
}

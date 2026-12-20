import 'package:firebase_auth/firebase_auth.dart';
import 'package:fixio/model/service_model.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/repository/service_repository.dart';
import 'package:fixio/repository/technician_repository.dart';
import 'package:fixio/view/technician/manage_skills_services_screen.dart';
import 'package:fixio/viewmodel/technician_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('shows active catalogue services and saves selected IDs', (
    tester,
  ) async {
    final serviceRepository = _FakeServiceRepository([
      _service('plumbing', 'Plumbing'),
      _service('electrical', 'Electrical'),
      _service('general', 'General Repair'),
      _service('painting', 'Painting', isActive: false),
    ]);
    final technicianRepository = _FakeTechnicianRepository(
      _technician(serviceIds: ['plumbing', 'legacy-service']),
    );
    final viewModel = TechnicianViewModel(
      technicianRepository: technicianRepository,
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ServiceRepository>.value(value: serviceRepository),
          ChangeNotifierProvider<TechnicianViewModel>.value(value: viewModel),
        ],
        child: MaterialApp(
          home: ManageSkillsServicesScreen(
            auth: _FakeFirebaseAuth(_FakeFirebaseUser('technician-id')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Electrical'), findsOneWidget);
    expect(find.text('General Repair'), findsNothing);
    expect(find.text('Service ID: plumbing'), findsOneWidget);
    expect(find.text('Service ID: electrical'), findsOneWidget);

    final plumbingTile = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'Plumbing'),
    );
    expect(plumbingTile.value, isTrue);

    await tester.tap(find.widgetWithText(CheckboxListTile, 'Plumbing'));
    await tester.pump();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Electrical'));
    await tester.pump();
    await tester.tap(find.text('Save Services'));
    await tester.pumpAndSettle();

    expect(technicianRepository.lastUpdatedData!['serviceIds'], ['electrical']);
    expect(find.text('Technician services updated.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Service _service(String id, String title, {bool isActive = true}) {
  return Service(
    id: id,
    title: title,
    categoryId: 'existing-category',
    isActive: isActive,
  );
}

Technician _technician({required List<String> serviceIds}) {
  return Technician(
    id: 'technician-id',
    name: 'Test Technician',
    phone: '5550100',
    serviceIds: serviceIds,
    experienceYears: 4,
    verificationStatus: 'approved',
    isAvailable: true,
  );
}

class _FakeServiceRepository implements ServiceRepository {
  _FakeServiceRepository(this.services);

  final List<Service> services;

  @override
  Future<List<Service>> getServices() async => services;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTechnicianRepository implements TechnicianRepository {
  _FakeTechnicianRepository(this.profile);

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseUser implements User {
  _FakeFirebaseUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  _FakeFirebaseAuth(this.currentUser);

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

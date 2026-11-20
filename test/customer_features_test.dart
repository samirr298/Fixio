import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:fixio/model/booking_history_model.dart';
import 'package:fixio/model/booking_model.dart';
import 'package:fixio/model/service_model.dart';
import 'package:fixio/model/technician_model.dart';
import 'package:fixio/model/user_model.dart';
import 'package:fixio/services/firestore_service.dart';
import 'package:fixio/services/favourite_firestore_service.dart';
import 'package:fixio/services/service_firestore_service.dart';
import 'package:fixio/view/booking/service_selection_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Customer profile settings', () {
    test(
      'updates stored settings without overwriting other profile data',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore.collection('users').doc('customer-1').set({
          'fullName': 'Customer One',
          'legacyField': 'preserve',
          'address': 'Old address',
        });

        final service = FirestoreService(
          firestore: firestore,
          currentUserId: () => 'customer-1',
        );
        await service.updateCustomerSettings(
          uid: 'customer-1',
          address: 'New address',
          pushNotificationsEnabled: false,
          smsNotificationsEnabled: true,
          preferredLanguage: 'English',
        );

        final data =
            (await firestore.collection('users').doc('customer-1').get())
                .data()!;
        expect(data['address'], 'New address');
        expect(data['pushNotificationsEnabled'], isFalse);
        expect(data['smsNotificationsEnabled'], isTrue);
        expect(data['preferredLanguage'], 'English');
        expect(data['fullName'], 'Customer One');
        expect(data['legacyField'], 'preserve');
      },
    );
  });

  test('rejects unauthenticated and cross-customer profile access', () async {
    final firestore = FakeFirebaseFirestore();
    await firestore.collection('users').doc('customer-2').set({
      'fullName': 'Customer Two',
    });
    final unauthenticated = FirestoreService(
      firestore: firestore,
      currentUserId: () => null,
    );
    final customerOne = FirestoreService(
      firestore: firestore,
      currentUserId: () => 'customer-1',
    );

    expect(
      () => unauthenticated.watchUserData(uid: 'customer-2'),
      throwsStateError,
    );
    await expectLater(
      customerOne.getUserData(uid: 'customer-2'),
      throwsStateError,
    );
    await expectLater(
      customerOne.updateCustomerSettings(
        uid: 'customer-2',
        address: 'Unauthorized update',
      ),
      throwsStateError,
    );
    expect(
      (await firestore.collection('users').doc('customer-2').get())
          .data()?['address'],
      isNull,
    );
  });

  test('missing preferences remain absent instead of using defaults', () {
    final user = UserModel.fromMap({
      'uid': 'customer-1',
      'fullName': 'Customer One',
      'email': 'customer@example.test',
      'phone': '5550100',
      'role': 'customer',
    });

    expect(user.pushNotificationsEnabled, isNull);
    expect(user.smsNotificationsEnabled, isNull);
    expect(user.preferredLanguage, isNull);
    expect(user.toMap().containsKey('pushNotificationsEnabled'), isFalse);
    expect(user.toMap().containsKey('smsNotificationsEnabled'), isFalse);
    expect(user.toMap().containsKey('preferredLanguage'), isFalse);
  });

  group('Favourite technicians', () {
    test(
      'stores technician reference and streams the live technician profile',
      () async {
        final firestore = FakeFirebaseFirestore();
        final technician = Technician(
          id: 'technician-1',
          name: 'Real Technician',
          phone: '5550100',
          serviceIds: const ['plumbing'],
          workType: 'Independent Contractor',
          location: 'Customer-provided area',
          rating: 4.6,
          reviewCount: 12,
          experienceYears: 5,
          verificationStatus: 'approved',
        );
        await firestore
            .collection('technicians')
            .doc(technician.id)
            .set(technician.toMap());
        final service = FavouriteFirestoreService(
          firestore: firestore,
          currentUserId: () => 'customer-1',
        );

        await service.addFavourite('customer-1', technician);
        final favouriteIds = await service
            .watchFavouriteIds('customer-1')
            .first;
        final favourites = await service
            .watchFavouriteTechnicians('customer-1')
            .first;

        expect(favouriteIds, ['technician-1']);
        expect(favourites, hasLength(1));
        expect(favourites.single.technician?.name, 'Real Technician');
        expect(favourites.single.technician?.rating, 4.6);

        await service.removeFavourite('customer-1', technician.id);
        expect(await service.watchFavouriteIds('customer-1').first, isEmpty);
      },
    );

    test('rejects favourite access for a different authenticated customer', () {
      final service = FavouriteFirestoreService(
        firestore: FakeFirebaseFirestore(),
        currentUserId: () => 'customer-1',
      );

      expect(() => service.watchFavouriteIds('customer-2'), throwsStateError);
    });

    test(
      'deleted technician profiles do not become fabricated favourites',
      () async {
        final firestore = FakeFirebaseFirestore();
        await firestore
            .collection('users')
            .doc('customer-1')
            .collection('favourites')
            .doc('deleted-technician')
            .set({'technicianId': 'deleted-technician'});
        final service = FavouriteFirestoreService(
          firestore: firestore,
          currentUserId: () => 'customer-1',
        );

        final entries = await service
            .watchFavouriteTechnicians('customer-1')
            .first;
        expect(entries, hasLength(1));
        expect(entries.single.technicianId, 'deleted-technician');
        expect(entries.single.technician, isNull);
      },
    );
  });

  test(
    'service catalogue uses titles separately from Firestore document IDs',
    () async {
      final firestore = FakeFirebaseFirestore();
      await firestore.collection('services').doc('random-service-document').set(
        {
          'title': 'Plumbing',
          'categoryId': 'random-category-document',
          'isActive': true,
        },
      );
      await firestore.collection('services').doc('electrical').set({
        'title': 'Electrical',
        'categoryId': 'another-category',
        'isActive': true,
      });

      final service = ServiceFirestoreService(firestore: firestore);
      final catalogue = await service.getServices();
      final plumbing = catalogue.singleWhere(
        (item) => item.title == 'Plumbing',
      );
      final electrical = await service.getServiceById('Electrical');

      expect(plumbing.id, 'random-service-document');
      expect(plumbing.canonicalId, 'plumbing');
      expect(electrical?.id, 'electrical');
      expect(electrical?.canonicalId, 'electrical');
    },
  );

  test('booking history maps assigned technician fields from the profile', () {
    final booking = BookingModel(
      id: 'booking-1',
      customerId: 'customer-1',
      customerName: 'Customer One',
      customerPhone: '',
      serviceId: 'plumbing',
      serviceName: 'Plumbing',
      serviceTitle: 'Kitchen pipe repair',
      category: 'Plumbing',
      description: 'Repair the leaking kitchen pipe.',
      address: 'Actual service address',
      appointmentDate: DateTime(2026, 8, 19),
      appointmentTime: '11:30 AM',
      assignedTechnicianId: 'technician-1',
      estimatedTotalNpr: 900,
    );
    final technician = Technician(
      id: 'technician-1',
      name: 'Profile Technician',
      phone: '',
      serviceIds: const ['plumbing'],
      workType: 'Licensed plumber',
      location: 'Actual service area',
      rating: 4.2,
      reviewCount: 7,
      experienceYears: 8,
      verificationStatus: 'approved',
    );

    final history = BookingHistoryModel.fromBooking(
      booking,
      technician: technician,
    );

    expect(history.specialistName, 'Profile Technician');
    expect(history.specialistTitle, 'Licensed plumber');
    expect(history.specialistRating, 4.2);
    expect(history.isVerifiedPro, isTrue);
    expect(history.serviceAddress, 'Actual service address');
    expect(history.estimatedTotalNpr, 900);
  });

  test(
    'booking history does not invent an unassigned technician or rating',
    () {
      final booking = BookingModel(
        id: 'booking-2',
        customerId: 'customer-1',
        customerName: 'Customer One',
        customerPhone: '',
        serviceId: 'electrical',
        serviceName: 'Electrical',
        serviceTitle: 'Outlet repair',
        category: 'Electrical',
        description: 'Repair the damaged outlet.',
        address: '',
        appointmentDate: null,
        appointmentTime: '',
        assignedTechnicianId: 'missing-technician',
      );

      final history = BookingHistoryModel.fromBooking(booking);

      expect(history.specialistName, 'Technician profile unavailable');
      expect(history.specialistRating, isNull);
      expect(history.isVerifiedPro, isFalse);
      expect(history.serviceAddress, isEmpty);
      expect(history.estimatedTotalNpr, isNull);
    },
  );

  test('missing booking status and type are not presented as known values', () {
    final booking = BookingModel.fromMap('legacy-booking', {
      'customerId': 'customer-1',
      'serviceId': 'plumbing',
      'serviceName': 'Plumbing',
    });

    final history = BookingHistoryModel.fromBooking(booking);

    expect(history.status, HistoryBookingStatus.unknown);
    expect(history.statusLabel, 'STATUS UNAVAILABLE');
    expect(history.tagLabel, 'Type unavailable');
    expect(booking.toMap().containsKey('status'), isFalse);
    expect(booking.toMap().containsKey('isEmergency'), isFalse);
  });

  test('missing technician fields have explicit unavailable states', () {
    final technician = Technician.fromMap('technician-3', {
      'name': 'Incomplete profile',
      'serviceIds': ['plumbing'],
    });

    expect(technician.location, isEmpty);
    expect(technician.hasLocationData, isFalse);
    expect(technician.ratingSummary, 'Rating unavailable');
    expect(technician.experienceSummary, 'Experience unavailable');
    expect(technician.completedJobsSummary, 'Completed job count unavailable');
    expect(technician.availabilitySummary, 'Availability not provided');
    expect(technician.verificationSummary, 'Verification status unavailable');
    expect(technician.toMap().containsKey('location'), isFalse);
    expect(technician.toMap().containsKey('rating'), isFalse);
    expect(technician.toMap().containsKey('experienceYears'), isFalse);
    expect(technician.toMap().containsKey('verificationStatus'), isFalse);
    expect(technician.toMap().containsKey('isAvailable'), isFalse);
  });

  test(
    'explicit zero and false technician values are preserved as real data',
    () {
      final technician = Technician.fromMap('technician-4', {
        'rating': 0,
        'reviewCount': 0,
        'experienceYears': 0,
        'completedJobs': 0,
        'verificationStatus': 'pending',
        'isAvailable': false,
      });

      expect(technician.ratingSummary, 'No ratings yet');
      expect(technician.experienceSummary, '0 years experience');
      expect(technician.completedJobsSummary, '0 completed jobs');
      expect(technician.verificationSummary, 'Verification pending');
      expect(technician.availabilitySummary, 'Unavailable');
    },
  );

  testWidgets('service selection searches active catalogue display names', (
    tester,
  ) async {
    String? selectedService;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: TextButton(
              onPressed: () async {
                final result = await showCanonicalServiceSelectionDialog(
                  context,
                  services: [
                    Service(
                      id: 'random-plumbing-document-id',
                      title: 'Plumbing',
                      categoryId: 'random-category-id',
                      isActive: true,
                    ),
                    Service(
                      id: 'random-electrical-document-id',
                      title: 'Electrical',
                      categoryId: 'another-random-category-id',
                      isActive: true,
                    ),
                    Service(
                      id: 'inactive-id',
                      title: 'Painting',
                      categoryId: 'category-id',
                      isActive: false,
                    ),
                    Service(
                      id: 'noncanonical-id',
                      title: 'General Repair',
                      categoryId: 'category-id',
                      isActive: true,
                    ),
                  ],
                );
                setState(() => selectedService = result);
              },
              child: Text(selectedService ?? 'Choose service'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Choose service'));
    await tester.pumpAndSettle();
    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Painting'), findsNothing);
    expect(find.text('General Repair'), findsNothing);
    await tester.enterText(find.byType(TextField), 'elect');
    await tester.pumpAndSettle();
    expect(find.text('Electrical'), findsOneWidget);
    expect(find.text('Plumbing'), findsNothing);
    await tester.tap(find.text('Electrical'));
    await tester.pumpAndSettle();
    expect(selectedService, 'Electrical');
  });
}

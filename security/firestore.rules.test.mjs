import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
} from 'firebase/firestore';

const projectId = 'demo-fixio-rules';
const rules = readFileSync(
  new URL('./firestore.rules.proposed', import.meta.url),
  'utf8',
);

let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: { rules },
  });
});

after(async () => {
  await testEnv?.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
});

function userDb(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

function adminDb(uid = 'admin-1') {
  return testEnv.authenticatedContext(uid, { admin: true }).firestore();
}

function anonymousDb() {
  return testEnv.unauthenticatedContext().firestore();
}

async function seed(path, data) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), data);
  });
}

function baseBooking(overrides = {}) {
  return {
    customerId: 'customer-1',
    customerName: 'Customer One',
    customerPhone: '+977 9800000000',
    serviceId: 'plumbing',
    serviceName: 'Plumbing',
    serviceTitle: 'Plumbing',
    category: 'Plumbing',
    description: 'Repair the leaking kitchen pipe.',
    address: 'Customer address',
    latitude: 27.7,
    longitude: 85.3,
    appointmentDate: Timestamp.fromDate(new Date('2027-01-15T00:00:00Z')),
    appointmentDateKey: '2027-01-15',
    appointmentTime: '10:00 AM',
    status: 'pending',
    assignedTechnicianId: null,
    isEmergency: false,
    createdAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    updatedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    ...overrides,
  };
}

function newBooking(overrides = {}) {
  return {
    ...baseBooking(overrides),
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

function baseEmergency(overrides = {}) {
  return {
    customerId: 'customer-1',
    customerName: 'Customer One',
    customerPhone: '+977 9800000000',
    category: 'Burst Pipe / Flooding',
    description: 'Water is flooding the kitchen.',
    latitude: 27.7,
    longitude: 85.3,
    address: 'Customer address',
    status: 'pending',
    assignedTechnicianId: null,
    createdAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    updatedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    ...overrides,
  };
}

function newEmergency(overrides = {}) {
  return {
    ...baseEmergency(overrides),
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
  };
}

describe('payment records', () => {
  it('allows approved technicians to read only their own records', async () => {
    await seedApprovedTechnician('tech-1');
    await seedApprovedTechnician('tech-3', ['plumbing']);
    await seedApprovedTechnician('tech-2', ['plumbing'], {
      verificationStatus: 'pending',
    });
    await seed('payments/payment-1', {
      technicianId: 'tech-1',
      grossAmount: 125,
    });
    await seed('payments/payment-2', {
      technicianId: 'tech-2',
      grossAmount: 200,
    });
    await seed('payments/payment-3', {
      technicianId: 'tech-3',
      grossAmount: 300,
    });

    const technician = userDb('tech-1');
    await assertSucceeds(getDoc(doc(technician, 'payments/payment-1')));
    await assertSucceeds(
      getDocs(
        query(
          collection(technician, 'payments'),
          where('technicianId', '==', 'tech-1'),
        ),
      ),
    );
    await assertFails(getDoc(doc(technician, 'payments/payment-2')));
    await assertFails(getDoc(doc(technician, 'payments/payment-3')));
    await assertFails(
      getDocs(
        query(
          collection(technician, 'payments'),
          where('technicianId', '==', 'tech-2'),
        ),
      ),
    );
    await assertFails(
      getDoc(doc(userDb('customer-1'), 'payments/payment-1')),
    );
    await assertFails(
      getDoc(doc(userDb('tech-2'), 'payments/payment-2')),
    );
    await assertFails(
      setDoc(doc(technician, 'payments/fabricated'), {
        technicianId: 'tech-1',
        grossAmount: 9999,
      }),
    );
    await assertFails(
      updateDoc(doc(technician, 'payments/payment-1'), {
        grossAmount: 9999,
      }),
    );
    await assertFails(deleteDoc(doc(technician, 'payments/payment-1')));
  });
});

async function seedApprovedTechnician(
  uid = 'tech-1',
  serviceIds = ['plumbing'],
  additionalFields = {},
) {
  await seed(`technicians/${uid}`, {
    uid,
    name: 'Approved Technician',
    phone: '+977 9810000000',
    serviceIds,
    workingHours: {},
    experienceYears: 5,
    verificationStatus: 'approved',
    isAvailable: true,
    ...additionalFields,
  });
}

describe('customer profile and favourites', () => {
  it('allows owner profile access while protecting role and identity fields', async () => {
    const owner = userDb('customer-1');
    const profile = doc(owner, 'users/customer-1');
    await assertSucceeds(
      setDoc(profile, {
        uid: 'customer-1',
        fullName: 'Customer One',
        email: 'customer@example.test',
        phone: '+977 9800000000',
        role: 'customer',
      }),
    );
    await assertSucceeds(getDoc(profile));
    await assertSucceeds(
      updateDoc(profile, {
        fullName: 'Updated Name',
        pushNotificationsEnabled: false,
      }),
    );
    await assertFails(
      updateDoc(profile, { role: 'Technician' }),
    );
    await assertFails(
      updateDoc(profile, { role: 'Admin' }),
    );
    await assertFails(
      updateDoc(profile, { email: 'attacker@example.test' }),
    );
    await assertFails(
      setDoc(doc(owner, 'users/attempted-admin'), {
        uid: 'customer-1',
        fullName: 'Customer One',
        email: 'customer@example.test',
        phone: '+977 9800000000',
        role: 'Admin',
      }),
    );
    await assertFails(getDoc(doc(userDb('customer-2'), 'users/customer-1')));
    await assertFails(getDoc(doc(anonymousDb(), 'users/customer-1')));
  });

  it('allows only the owning customer to read and mutate favourites', async () => {
    const favourite = doc(
      userDb('customer-1'),
      'users/customer-1/favourites/tech-1',
    );
    await assertSucceeds(
      setDoc(favourite, {
        technicianId: 'tech-1',
        addedAt: serverTimestamp(),
      }),
    );
    await seed('users/customer-1/favourites/legacy-tech', {
      technicianId: 'legacy-tech',
      addedAt: Timestamp.fromDate(new Date('2026-12-19T00:00:00Z')),
      legacyDisplayName: 'Legacy favorite field',
    });
    await assertSucceeds(
      setDoc(
        doc(
          userDb('customer-1'),
          'users/customer-1/favourites/legacy-tech',
        ),
        {
          technicianId: 'legacy-tech',
          addedAt: serverTimestamp(),
        },
        { merge: true },
      ),
    );
    await assertSucceeds(getDoc(favourite));
    await assertSucceeds(
      getDocs(collection(userDb('customer-1'), 'users/customer-1/favourites')),
    );
    await assertFails(
      getDoc(doc(userDb('customer-2'), 'users/customer-1/favourites/tech-1')),
    );
    await assertFails(
      deleteDoc(
        doc(userDb('customer-2'), 'users/customer-1/favourites/tech-1'),
      ),
    );
    await assertFails(
      getDocs(
        collection(anonymousDb(), 'users/customer-1/favourites'),
      ),
    );
  });

  it('lets users clear only their own notifications', async () => {
    await seed('users/customer-1/notifications/notice-1', {
      title: 'Booking update',
      read: false,
    });

    await assertSucceeds(
      deleteDoc(
        doc(userDb('customer-1'), 'users/customer-1/notifications/notice-1'),
      ),
    );
    await seed('users/customer-1/notifications/notice-2', {
      title: 'Another booking update',
      read: false,
    });
    await assertFails(
      deleteDoc(
        doc(userDb('customer-2'), 'users/customer-1/notifications/notice-2'),
      ),
    );
  });
});

describe('service catalogue', () => {
  it('allows authenticated reads and restricts catalogue creation to admins', async () => {
    await seed('services/plumbing', {
      title: 'Plumbing',
      categoryId: 'home-repair',
      isActive: true,
    });

    describe('pricing rules', () => {
      it('keeps pricing configuration inaccessible to client SDKs', async () => {
        await seed('pricing_rules/default', {
          enabled: true,
          travelFeePaisaPerKm: 100,
        });

        await assertFails(getDoc(doc(userDb('customer-1'), 'pricing_rules/default')));
        await assertFails(
          setDoc(doc(userDb('customer-1'), 'pricing_rules/default'), {
            enabled: true,
          }),
        );
        await assertFails(getDoc(doc(adminDb(), 'pricing_rules/default')));
      });
    });
    await seed('service_categories/home-repair', {
      title: 'Home Repair',
      icon: 'handyman',
      subServices: ['Plumbing'],
      isPopular: true,
    });

    await assertSucceeds(getDocs(collection(userDb('customer-1'), 'services')));
    await assertSucceeds(
      getDocs(collection(userDb('customer-1'), 'service_categories')),
    );
    await assertFails(getDocs(collection(anonymousDb(), 'services')));
    await assertFails(
      setDoc(doc(userDb('customer-1'), 'services/electrical'), {
        title: 'Electrical',
        categoryId: 'home-repair',
        isActive: true,
      }),
    );
    await assertFails(
      setDoc(doc(userDb('customer-1'), 'service_categories/electrical'), {
        title: 'Electrical',
        icon: 'bolt',
        subServices: [],
        isPopular: false,
      }),
    );
    await assertSucceeds(
      setDoc(doc(adminDb(), 'services/electrical'), {
        title: 'Electrical',
        categoryId: 'home-repair',
        isActive: true,
      }),
    );
    await assertSucceeds(
      setDoc(doc(adminDb(), 'service_categories/electrical'), {
        title: 'Electrical',
        icon: 'bolt',
        subServices: [],
        isPopular: false,
      }),
    );
    await assertFails(
      setDoc(doc(adminDb(), 'services/unknown'), {
        title: 'Unknown',
        categoryId: 'home-repair',
        isActive: true,
      }),
    );
    await assertFails(
      updateDoc(doc(adminDb(), 'services/electrical'), { isActive: false }),
    );
  });
});

describe('technician verification', () => {
  it('allows technicians to read only their own profile and denies client listing', async () => {
    await seedApprovedTechnician('tech-1');

    await assertSucceeds(
      getDoc(doc(userDb('tech-1'), 'technicians/tech-1')),
    );
    await assertFails(
      getDoc(doc(userDb('customer-1'), 'technicians/tech-1')),
    );
    await assertFails(
      getDoc(doc(userDb('tech-2'), 'technicians/tech-1')),
    );
    await assertFails(
      getDocs(collection(userDb('customer-1'), 'technicians')),
    );
  });

  it('allows self-registration as pending but prevents self-approval', async () => {
    const profile = doc(userDb('tech-1'), 'technicians/tech-1');
    const profileData = {
      uid: 'tech-1',
      name: 'Technician One',
      phone: '+977 9810000000',
      serviceIds: ['plumbing'],
      workingHours: {},
      experienceYears: 5,
      verificationStatus: 'pending',
      isAvailable: false,
      rating: 0,
      reviewCount: 0,
    };
    await assertSucceeds(setDoc(profile, profileData));
    await assertFails(
      setDoc(doc(userDb('tech-2'), 'technicians/tech-2'), {
        ...profileData,
        uid: 'tech-2',
        verificationStatus: 'approved',
      }),
    );
    await assertFails(updateDoc(profile, { verificationStatus: 'approved' }));
    await assertFails(
      updateDoc(doc(adminDb(), 'technicians/tech-1'), {
        verificationStatus: 'approved',
      }),
    );
    await assertFails(
      updateDoc(doc(userDb('tech-2'), 'technicians/tech-1'), {
        verificationStatus: 'approved',
      }),
    );
  });

  it('prevents availability while unapproved or holding an emergency lock', async () => {
    await seedApprovedTechnician('locked-tech', ['plumbing'], {
      activeEmergencyRequestId: 'emergency-1',
    });
    await seed('technicians/pending-tech', {
      uid: 'pending-tech',
      name: 'Pending Technician',
      phone: '+977 9810000001',
      serviceIds: ['plumbing'],
      workingHours: {},
      experienceYears: 2,
      verificationStatus: 'pending',
      isAvailable: false,
    });

    await assertFails(
      updateDoc(doc(userDb('locked-tech'), 'technicians/locked-tech'), {
        isAvailable: true,
      }),
    );
    await assertSucceeds(
      updateDoc(doc(userDb('locked-tech'), 'technicians/locked-tech'), {
        isAvailable: false,
      }),
    );
    await assertFails(
      updateDoc(doc(userDb('pending-tech'), 'technicians/pending-tech'), {
        isAvailable: true,
      }),
    );
  });

  it('rejects invalid technician coverage coordinates and radius', async () => {
    await seedApprovedTechnician('coverage-tech');
    const profile = doc(userDb('coverage-tech'), 'technicians/coverage-tech');

    await assertFails(
      updateDoc(profile, {
        latitude: 91,
        longitude: 85,
        serviceRadiusKm: 20,
      }),
    );
    await assertFails(
      updateDoc(profile, {
        latitude: 27,
        longitude: 85,
        serviceRadiusKm: -1,
      }),
    );
    await assertSucceeds(
      updateDoc(profile, {
        latitude: 27,
        longitude: 85,
        serviceRadiusKm: 20,
      }),
    );
  });

  it('allows valid self-service pricing updates and rejects invalid pricing', async () => {
    await seedApprovedTechnician('pricing-tech');
    const profile = doc(userDb('pricing-tech'), 'technicians/pricing-tech');

    await assertSucceeds(
      updateDoc(profile, {
        hourlyRate: 1200,
        calloutFee: 250,
        serviceRates: { plumbing: 900, electrical: 1100 },
      }),
    );
    await assertFails(updateDoc(profile, { hourlyRate: -1 }));
    await assertFails(
      updateDoc(profile, { serviceRates: { unknown_service: 100 } }),
    );
  });
});

describe('booking ownership and status rules', () => {
  it('allows a customer to create only a valid pending unassigned booking', async () => {
    await assertSucceeds(
      setDoc(doc(userDb('customer-1'), 'bookings/booking-own'), newBooking()),
    );
    await seed(
      'users/customer-1/favourites/tech-1',
      {
        technicianId: 'tech-1',
        addedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
      },
    );
    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-preferred-technician'),
        newBooking({ preferredTechnicianId: 'tech-1' }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-with-budget'),
        newBooking({ customerBudgetPaisa: 125000 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-invalid-budget'),
        newBooking({ customerBudgetPaisa: -100 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-unsaved-technician'),
        newBooking({ preferredTechnicianId: 'tech-2' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-invalid-preference'),
        newBooking({ preferredTechnicianId: 12 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-2'), 'bookings/booking-foreign'),
        newBooking({ customerId: 'customer-1' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-invalid-status'),
        newBooking({ status: 'completed' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-assigned'),
        newBooking({ assignedTechnicianId: 'tech-1' }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-invalid-service'),
        newBooking({ serviceId: 'general_repair' }),
      ),
    );
    const missingPhone = newBooking();
    delete missingPhone.customerPhone;
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-missing-phone'),
        missingPhone,
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-invalid-location'),
        newBooking({ latitude: 91 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-with-estimate'),
        newBooking({ estimatedTotalNpr: 1500 }),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'bookings/booking-with-payout'),
        newBooking({ payoutRate: '0.8' }),
      ),
    );
  });

  it('allows missing booking reads used by not-found and create flows', async () => {
    const db = userDb('customer-1');
    const bookingRef = doc(db, 'bookings/booking-txn');
    await assertSucceeds(getDoc(bookingRef));
    await assertSucceeds(
      runTransaction(db, async (transaction) => {
        await transaction.get(bookingRef);
        transaction.set(bookingRef, newBooking());
      }),
    );
    await assertSucceeds(
      setDoc(doc(db, 'bookings/booking-direct-create'), newBooking()),
    );
  });

  it('allows owner-scoped history queries and denies other customers', async () => {
    await seed('bookings/booking-1', baseBooking());
    await seed(
      'bookings/booking-2',
      baseBooking({
        customerId: 'customer-2',
        customerPhone: '+977 9800000002',
        address: 'Another customer address',
      }),
    );

    const ownerQuery = query(
      collection(userDb('customer-1'), 'bookings'),
      where('customerId', '==', 'customer-1'),
    );
    await assertSucceeds(getDocs(ownerQuery));
    await assertFails(
      getDoc(doc(userDb('customer-1'), 'bookings/booking-2')),
    );
    await assertFails(getDocs(collection(userDb('customer-1'), 'bookings')));
    await assertFails(
      getDocs(collection(anonymousDb(), 'bookings')),
    );
  });

  it('allows only an approved assigned technician to read the booking', async () => {
    await seedApprovedTechnician();
    await seed(
      'bookings/assigned',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );

    await assertSucceeds(
      getDoc(doc(userDb('tech-1'), 'bookings/assigned')),
    );
    await assertFails(
      getDoc(doc(userDb('tech-2'), 'bookings/assigned')),
    );
    await assertFails(
      getDocs(
        query(
          collection(userDb('tech-1'), 'bookings'),
          where('status', '==', 'pending'),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(userDb('tech-1'), 'bookings'),
          where('assignedTechnicianId', '==', 'tech-1'),
        ),
      ),
    );
  });

  it('allows individual offer reads but keeps offer-list queries private to the API', async () => {
    await seedApprovedTechnician('tech-1');
    await seedApprovedTechnician('tech-2');
    await seed(
      'bookings/offered',
      baseBooking({
        offeredTechnicianIds: ['tech-1'],
        dispatchStatus: 'offered',
      }),
    );

    await assertSucceeds(
      getDoc(doc(userDb('tech-1'), 'bookings/offered')),
    );
    await assertFails(
      getDoc(doc(userDb('tech-2'), 'bookings/offered')),
    );
    await assertFails(
      getDocs(
        query(
          collection(userDb('tech-1'), 'bookings'),
          where('offeredTechnicianIds', 'array-contains', 'tech-1'),
        ),
      ),
    );
    await assertFails(
      getDocs(collection(userDb('tech-1'), 'bookings')),
    );
    await assertFails(
      updateDoc(doc(userDb('tech-1'), 'bookings/offered'), {
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('requires the trusted API for assigned booking status transitions', async () => {
    await seedApprovedTechnician('tech-1');
    await seedApprovedTechnician('tech-2');
    await seed('technicians/tech-pending', {
      uid: 'tech-pending',
      name: 'Pending Technician',
      phone: '+977 9810000001',
      serviceIds: ['plumbing'],
      workingHours: {},
      experienceYears: 2,
      verificationStatus: 'pending',
    });
    await seed(
      'bookings/assigned-to-tech-1',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'bookings/assigned-to-tech-2',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-2',
      }),
    );
    await seed(
      'bookings/assigned-to-pending-tech',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-pending',
      }),
    );

    const tech1 = userDb('tech-1');
    const ownBooking = doc(tech1, 'bookings/assigned-to-tech-1');
    await assertFails(
      updateDoc(ownBooking, {
        status: 'accepted',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ownBooking, {
        status: 'completed',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(tech1, 'bookings/assigned-to-tech-2'), {
        status: 'accepted',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(ownBooking, {
        customerPhone: '+977 9800000001',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(userDb('tech-pending'), 'bookings/assigned-to-pending-tech'), {
        status: 'accepted',
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('requires the trusted API for cancellation, rescheduling, and conflicts', async () => {
    await seed(
      'bookings/cancel-me',
      baseBooking({ offeredTechnicianIds: ['tech-1'] }),
    );
    await seed(
      'bookings/reschedule-me',
      baseBooking({ offeredTechnicianIds: ['tech-1'] }),
    );
    await seed(
      'bookings/assigned-reschedule',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed('bookings/foreign', baseBooking({ customerId: 'customer-2' }));

    const owner = userDb('customer-1');
    await assertFails(
      updateDoc(doc(owner, 'bookings/cancel-me'), {
        status: 'cancelled',
        cancellationReason: 'Schedule changed',
        cancelledAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
        offeredTechnicianIds: [],
      }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/reschedule-me'), {
        status: 'rescheduled',
        appointmentDate: Timestamp.fromDate(
          new Date('2027-02-20T00:00:00Z'),
        ),
        appointmentDateKey: '2027-02-20',
        appointmentTime: '11:00 AM',
        updatedAt: serverTimestamp(),
        offeredTechnicianIds: [],
      }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/reschedule-me'), {
        appointmentDate: Timestamp.fromDate(
          new Date('2027-03-20T00:00:00Z'),
        ),
        appointmentDateKey: '2027-03-20',
        appointmentTime: '12:00 PM',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/foreign'), { status: 'cancelled' }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/reschedule-me'), {
        status: 'completed',
      }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/reschedule-me'), {
        assignedTechnicianId: 'tech-1',
      }),
    );
    await assertFails(
      updateDoc(doc(owner, 'bookings/assigned-reschedule'), {
        status: 'rescheduled',
        appointmentDate: Timestamp.fromDate(
          new Date('2027-02-20T00:00:00Z'),
        ),
        appointmentTime: '11:00 AM',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(userDb('tech-1'), 'scheduling_conflicts/forged'), {
        bookingId: 'assigned-reschedule',
        technicianId: 'tech-1',
        customerId: 'customer-1',
        serviceTitle: 'Plumbing',
        reason: 'I cannot make it.',
        status: 'pending_customer_response',
        createdAt: serverTimestamp(),
      }),
    );
  });

  it('does not allow customers or custom-claim clients to assign bookings', async () => {
    await seedApprovedTechnician('tech-plumber', ['plumbing']);
    await seedApprovedTechnician('tech-electrician', ['electrical']);
    await seed(
      'bookings/pending',
      baseBooking(),
    );

    await assertFails(
      updateDoc(doc(userDb('customer-1'), 'bookings/pending'), {
        status: 'assigned',
        assignedTechnicianId: 'tech-plumber',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(userDb('tech-plumber'), 'bookings/pending'), {
        status: 'assigned',
        assignedTechnicianId: 'tech-plumber',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(adminDb(), 'bookings/pending'), {
        status: 'assigned',
        assignedTechnicianId: 'tech-plumber',
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('slot reservation rules', () => {
  it('allows only booking participants to read existing reservations', async () => {
    await seedApprovedTechnician();
    await seed(
      'bookings/assigned',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed('slot_reservations/slot-1', {
      bookingId: 'assigned',
      technicianId: 'tech-1',
      date: '2027-1-15',
      time: '10:00 AM',
      reservedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    });

    await assertSucceeds(
      getDoc(doc(userDb('customer-1'), 'slot_reservations/slot-1')),
    );
    await assertSucceeds(
      getDoc(doc(userDb('tech-1'), 'slot_reservations/slot-1')),
    );
    await assertFails(
      getDoc(doc(userDb('customer-2'), 'slot_reservations/slot-1')),
    );
    await assertFails(
      getDoc(doc(anonymousDb(), 'slot_reservations/slot-1')),
    );
  });

  it('allows missing reservation reads but requires the trusted API to cancel', async () => {
    await seedApprovedTechnician();
    await seed(
      'bookings/without-slot',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );

    const db = userDb('customer-1');
    const bookingRef = doc(db, 'bookings/without-slot');
    const missingSlotRef = doc(db, 'slot_reservations/missing-slot');
    await assertSucceeds(getDoc(missingSlotRef));
    await assertFails(
      runTransaction(db, async (transaction) => {
        await transaction.get(bookingRef);
        const slot = await transaction.get(missingSlotRef);
        if (slot.exists()) transaction.delete(missingSlotRef);
        transaction.update(bookingRef, {
          status: 'cancelled',
          cancellationReason: 'Schedule changed',
          cancelledAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }),
    );
  });

  it('denies client-side slot release even when booking cancellation is attempted', async () => {
    await seedApprovedTechnician();
    await seed(
      'bookings/to-cancel',
      baseBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed('slot_reservations/slot-cancel', {
      bookingId: 'to-cancel',
      technicianId: 'tech-1',
      date: '2027-1-15',
      time: '10:00 AM',
      reservedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    });

    const db = userDb('customer-1');
    const bookingRef = doc(db, 'bookings/to-cancel');
    const slotRef = doc(db, 'slot_reservations/slot-cancel');
    await assertFails(
      runTransaction(db, async (transaction) => {
        await transaction.get(bookingRef);
        await transaction.get(slotRef);
        transaction.update(bookingRef, {
          status: 'cancelled',
          cancellationReason: 'Schedule changed',
          cancelledAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
        transaction.delete(slotRef);
      }),
    );
  });

  it('requires the trusted backend to reserve a new assigned slot', async () => {
    await seedApprovedTechnician();
    await seed('bookings/to-reschedule', baseBooking({
      status: 'assigned',
      assignedTechnicianId: 'tech-1',
    }));
    await seed('slot_reservations/old-slot', {
      bookingId: 'to-reschedule',
      technicianId: 'tech-1',
      date: '2027-1-15',
      time: '10:00 AM',
      reservedAt: Timestamp.fromDate(new Date('2026-12-20T00:00:00Z')),
    });

    const db = userDb('customer-1');
    const bookingRef = doc(db, 'bookings/to-reschedule');
    const oldSlotRef = doc(db, 'slot_reservations/old-slot');
    const newSlotRef = doc(db, 'slot_reservations/new-slot');
    await assertFails(
      runTransaction(db, async (transaction) => {
        await transaction.get(bookingRef);
        await transaction.get(oldSlotRef);
        await transaction.get(newSlotRef);
        transaction.update(bookingRef, {
          status: 'rescheduled',
          appointmentDate: Timestamp.fromDate(
            new Date('2027-02-20T00:00:00Z'),
          ),
          appointmentTime: '11:00 AM',
          updatedAt: serverTimestamp(),
        });
      }),
    );
  });

  it('does not allow a custom-claim client to assign a job or create a slot', async () => {
    await seedApprovedTechnician();
    await seed('bookings/to-assign', baseBooking());

    await assertFails(
      updateDoc(doc(adminDb(), 'bookings/to-assign'), {
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
        updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      setDoc(doc(adminDb(), 'slot_reservations/assigned-slot'), {
        bookingId: 'to-assign',
        technicianId: 'tech-1',
        date: '2027-1-15',
        time: '10:00 AM',
        reservedAt: serverTimestamp(),
      }),
    );
  });

  it('does not allow customers to create or alter reservation documents', async () => {
    await assertFails(
      setDoc(doc(userDb('customer-1'), 'slot_reservations/arbitrary'), {
        bookingId: 'unknown',
        technicianId: 'tech-1',
        date: '2027-1-15',
        time: '10:00 AM',
        reservedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(doc(userDb('customer-1'), 'slot_reservations/arbitrary'), {
        technicianId: 'tech-2',
      }),
    );
  });
});

describe('emergency request rules', () => {
  it('allows owner creation and access while denying other customers', async () => {
    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/request-1'),
        newEmergency(),
      ),
    );
    await assertSucceeds(
      getDoc(doc(userDb('customer-1'), 'emergency_requests/request-1')),
    );
    await assertFails(
      getDoc(doc(userDb('customer-2'), 'emergency_requests/request-1')),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(userDb('customer-1'), 'emergency_requests'),
          where('customerId', '==', 'customer-1'),
        ),
      ),
    );
    await assertFails(
      setDoc(
        doc(userDb('customer-2'), 'emergency_requests/forged'),
        newEmergency({ customerId: 'customer-1' }),
      ),
    );
    await assertFails(
      getDoc(doc(anonymousDb(), 'emergency_requests/request-1')),
    );
  });

  it('allows emergency creation both with and without a valid pricing quote', async () => {
    await seed('pricing_quotes/quote-1', {
      customerId: 'customer-1',
      category: 'Burst Pipe / Flooding',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      status: 'available',
      currency: 'NPR',
      minimumPaisa: 50000,
      maximumPaisa: 100000,
      expiresAt: Timestamp.fromDate(
        new Date(Date.now() + 60 * 60 * 1000),
      ),
    });

    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/no-quote'),
        newEmergency(),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/with-quote'),
        newEmergency({ pricingQuoteId: 'quote-1' }),
      ),
    );
  });

  it("rejects an emergency request linked to another customer's quote", async () => {
    await seed('pricing_quotes/quote-foreign', {
      customerId: 'customer-2',
      category: 'Burst Pipe / Flooding',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      status: 'available',
      currency: 'NPR',
      minimumPaisa: 50000,
      maximumPaisa: 100000,
      expiresAt: Timestamp.fromDate(
        new Date(Date.now() + 60 * 60 * 1000),
      ),
    });

    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/foreign-quote'),
        newEmergency({ pricingQuoteId: 'quote-foreign' }),
      ),
    );
  });

  it('rejects customer-supplied trusted estimates on emergency creation', async () => {
    await assertFails(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/with-estimates'),
        newEmergency({
          estimatedEtaMinutes: 20,
          estimatedCostNpr: 1500,
        }),
      ),
    );
    await assertSucceeds(
      setDoc(
        doc(userDb('customer-1'), 'emergency_requests/without-estimates'),
        newEmergency(),
      ),
    );
  });

  it('requires the trusted API for emergency cancellation', async () => {
    await seed('emergency_requests/cancellable', baseEmergency());
    await seed(
      'emergency_requests/assigned',
      baseEmergency({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );

    await assertFails(
      updateDoc(
        doc(userDb('customer-1'), 'emergency_requests/cancellable'),
        {
          status: 'cancelled',
          cancelledAt: serverTimestamp(),
          cancelledBy: 'customer-1',
          updatedAt: serverTimestamp(),
        },
      ),
    );
    await assertFails(
      updateDoc(
        doc(userDb('customer-1'), 'emergency_requests/assigned'),
        { status: 'cancelled' },
      ),
    );
  });

  it('limits technician reads to assigned requests and denies status changes', async () => {
    await seedApprovedTechnician();
    await seed(
      'emergency_requests/assigned',
      baseEmergency({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/unassigned',
      baseEmergency({ customerId: 'customer-2' }),
    );

    const tech = userDb('tech-1');
    await assertSucceeds(
      getDoc(doc(tech, 'emergency_requests/assigned')),
    );
    await assertFails(
      getDoc(doc(tech, 'emergency_requests/unassigned')),
    );
    await assertFails(
      updateDoc(doc(tech, 'emergency_requests/assigned'), {
        status: 'en_route',
      }),
    );
    await seed(
      'emergency_requests/invalid-transition',
      baseEmergency({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await assertFails(
      updateDoc(doc(tech, 'emergency_requests/invalid-transition'), {
        status: 'completed',
      }),
    );
    await assertFails(
      updateDoc(doc(tech, 'emergency_requests/assigned'), {
        customerPhone: '+977 9800000001',
      }),
    );
  });

  it('keeps emergency assignment unavailable to clients, including custom claims', async () => {
    await seedApprovedTechnician();
    await seed('emergency_requests/new', baseEmergency());

    await assertFails(
      updateDoc(
        doc(userDb('customer-1'), 'emergency_requests/new'),
        { assignedTechnicianId: 'tech-1', status: 'assigned' },
      ),
    );
    await assertFails(
      updateDoc(
        doc(adminDb(), 'emergency_requests/new'),
        { assignedTechnicianId: 'tech-1', status: 'assigned' },
      ),
    );
    await seed('emergency_requests/unapproved-target', baseEmergency());
    await assertFails(
      updateDoc(
        doc(adminDb(), 'emergency_requests/unapproved-target'),
        { assignedTechnicianId: 'tech-missing', status: 'assigned' },
      ),
    );
  });

  it('keeps dispatch metadata, estimates, and technician locks server-controlled', async () => {
    await seed('emergency_requests/pending', baseEmergency());
    await seedApprovedTechnician('tech-1');

    const customerRequest = doc(
      userDb('customer-1'),
      'emergency_requests/pending',
    );
    await assertFails(
      updateDoc(customerRequest, { estimatedEtaMinutes: 20 }),
    );
    await assertFails(
      updateDoc(customerRequest, { estimatedCostNpr: 1500 }),
    );
    await assertFails(
      updateDoc(customerRequest, {
        dispatchStatus: 'assigned',
        assignedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(
        doc(userDb('tech-1'), 'technicians/tech-1'),
        { activeEmergencyRequestId: 'pending' },
      ),
    );
  });

  it('keeps dispatch metadata, estimates, and technician locks server-controlled', async () => {
    await seed('emergency_requests/pending', baseEmergency());
    await seedApprovedTechnician('tech-1');

    const customerRequest = doc(
      userDb('customer-1'),
      'emergency_requests/pending',
    );
    await assertFails(
      updateDoc(customerRequest, { estimatedEtaMinutes: 20 }),
    );
    await assertFails(
      updateDoc(customerRequest, { estimatedCostNpr: 1500 }),
    );
    await assertFails(
      updateDoc(customerRequest, {
        dispatchStatus: 'assigned',
        assignedAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(
        doc(userDb('tech-1'), 'technicians/tech-1'),
        { activeEmergencyRequestId: 'pending' },
      ),
    );
  });

  it('allows only the owning customer to read fresh assigned-technician location', async () => {
    await seedApprovedTechnician('tech-1', ['plumbing'], {
      activeEmergencyRequestId: 'tracked',
    });
    await seed(
      'emergency_requests/tracked',
      baseEmergency({
        status: 'en_route',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/tracked/tracking/latest',
      {
        requestId: 'tracked',
        technicianId: 'tech-1',
        latitude: 27.7,
        longitude: 85.3,
        updatedAt: Timestamp.fromDate(new Date()),
        expiresAt: Timestamp.fromDate(new Date(Date.now() + 60_000)),
      },
    );

    const location = doc(
      userDb('customer-1'),
      'emergency_requests/tracked/tracking/latest',
    );
    await assertSucceeds(getDoc(location));
    await assertFails(
      getDoc(
        doc(
          userDb('customer-2'),
          'emergency_requests/tracked/tracking/latest',
        ),
      ),
    );
    await assertFails(
      getDoc(doc(userDb('tech-1'), 'emergency_requests/tracked/tracking/latest')),
    );
    await assertFails(getDoc(doc(anonymousDb(), 'emergency_requests/tracked/tracking/latest')));

    await assertFails(
      setDoc(location, {
        requestId: 'tracked',
        technicianId: 'tech-1',
        latitude: 27.71,
        longitude: 85.31,
      }),
    );
    await assertFails(
      setDoc(
        doc(
          userDb('tech-1'),
          'emergency_requests/tracked/tracking/latest',
        ),
        {
          requestId: 'tracked',
          technicianId: 'tech-1',
          latitude: 27.71,
          longitude: 85.31,
        },
      ),
    );
  });

  it('immediately denies customer tracking after the technician lock is cleared', async () => {
    await seedApprovedTechnician('tech-1', ['plumbing'], {
      activeEmergencyRequestId: 'lock-cleared',
    });
    await seed(
      'emergency_requests/lock-cleared',
      baseEmergency({
        status: 'en_route',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/lock-cleared/tracking/latest',
      {
        requestId: 'lock-cleared',
        technicianId: 'tech-1',
        latitude: 27.7,
        longitude: 85.3,
        updatedAt: Timestamp.fromDate(new Date()),
        expiresAt: Timestamp.fromDate(new Date(Date.now() + 60_000)),
      },
    );

    const location = doc(
      userDb('customer-1'),
      'emergency_requests/lock-cleared/tracking/latest',
    );
    await assertSucceeds(getDoc(location));

    await testEnv.withSecurityRulesDisabled(async (context) => {
      await updateDoc(
        doc(context.firestore(), 'technicians/tech-1'),
        { activeEmergencyRequestId: null },
      );
    });

    await assertFails(getDoc(location));
  });

  it('denies stale, mismatched, and terminal emergency tracking data', async () => {
    await seedApprovedTechnician('tech-1');
    await seed(
      'emergency_requests/stale',
      baseEmergency({
        status: 'arrived',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/stale/tracking/latest',
      {
        requestId: 'stale',
        technicianId: 'tech-1',
        latitude: 27.7,
        longitude: 85.3,
        expiresAt: Timestamp.fromDate(new Date(Date.now() - 60_000)),
      },
    );
    await seed(
      'emergency_requests/mismatch',
      baseEmergency({
        status: 'en_route',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/mismatch/tracking/latest',
      {
        requestId: 'mismatch',
        technicianId: 'tech-other',
        latitude: 27.7,
        longitude: 85.3,
        expiresAt: Timestamp.fromDate(new Date(Date.now() + 60_000)),
      },
    );
    await seed(
      'emergency_requests/finished',
      baseEmergency({
        status: 'completed',
        assignedTechnicianId: 'tech-1',
      }),
    );
    await seed(
      'emergency_requests/finished/tracking/latest',
      {
        requestId: 'finished',
        technicianId: 'tech-1',
        latitude: 27.7,
        longitude: 85.3,
        expiresAt: Timestamp.fromDate(new Date(Date.now() + 60_000)),
      },
    );

    for (const requestId of ['stale', 'mismatch', 'finished']) {
      await assertFails(
        getDoc(
          doc(
            userDb('customer-1'),
            `emergency_requests/${requestId}/tracking/latest`,
          ),
        ),
      );
    }
  });
});

describe('emergency ratings', () => {
  it('denies client review writes so aggregates can only be updated by the trusted API', async () => {
    await seedApprovedTechnician();
    await seed(
      'emergency_requests/review-1',
      baseEmergency({
        status: 'completed',
        assignedTechnicianId: 'tech-1',
      }),
    );
    const customer = userDb('customer-1');
    const requestRef = doc(customer, 'emergency_requests/review-1');
    const ratingRef = doc(customer, 'ratings/review-1');

    await assertFails(
      runTransaction(customer, async (transaction) => {
        await transaction.get(requestRef);
        transaction.set(ratingRef, {
          requestId: 'review-1',
          customerId: 'customer-1',
          technicianId: 'tech-1',
          stars: 5,
          compliments: ['Professional'],
          reviewText: 'Arrived promptly.',
          tipAmount: 0,
          moderationStatus: 'pending',
          visibility: 'private',
          createdAt: serverTimestamp(),
        });
        transaction.update(requestRef, {
          isRated: true,
          rating: 5,
          updatedAt: serverTimestamp(),
        });
      }),
    );
    await assertFails(getDoc(ratingRef));
    await assertSucceeds(getDoc(doc(adminDb(), 'ratings/review-1')));
    await assertFails(
      setDoc(ratingRef, {
        requestId: 'review-1',
        customerId: 'customer-1',
        technicianId: 'tech-1',
        stars: 1,
        compliments: [],
        reviewText: 'Changed review',
        tipAmount: 0,
        moderationStatus: 'pending',
        visibility: 'private',
        createdAt: serverTimestamp(),
      }),
    );
    await assertFails(
      updateDoc(requestRef, {
        isRated: true,
        rating: 5,
        updatedAt: serverTimestamp(),
      }),
    );
  });

  it('denies direct review creation for invalid and non-completed jobs', async () => {
    await seedApprovedTechnician();
    await seed(
      'emergency_requests/not-complete',
      baseEmergency({
        status: 'in_progress',
        assignedTechnicianId: 'tech-1',
      }),
    );
    const customer = userDb('customer-1');
    await assertFails(
      setDoc(doc(customer, 'ratings/not-complete'), {
        requestId: 'not-complete',
        customerId: 'customer-1',
        technicianId: 'tech-1',
        stars: 7,
        compliments: [],
        reviewText: '',
        tipAmount: 0,
        moderationStatus: 'pending',
        visibility: 'private',
        createdAt: serverTimestamp(),
      }),
    );
  });
});

describe('emergency escalations', () => {
  it('records an eligible customer escalation and denies forged queue entries', async () => {
    await seed(
      'emergency_requests/escalate-1',
      baseEmergency({ status: 'pending' }),
    );
    const customer = userDb('customer-1');
    const requestRef = doc(customer, 'emergency_requests/escalate-1');
    const escalationRef = doc(customer, 'escalations/escalation-1');

    await assertSucceeds(
      runTransaction(customer, async (transaction) => {
        await transaction.get(requestRef);
        transaction.update(requestRef, {
          escalationId: 'escalation-1',
          escalationStatus: 'open',
          escalationReason: 'Delayed',
          escalationResolution: 'Please contact me',
          escalationNotes: '',
          escalatedAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
        transaction.set(escalationRef, {
          requestId: 'escalate-1',
          customerId: 'customer-1',
          technicianId: null,
          requestStatus: 'pending',
          reason: 'Delayed',
          requestedNextStep: 'Please contact me',
          notes: '',
          queue: 'emergency_support',
          status: 'open',
          createdAt: serverTimestamp(),
          updatedAt: serverTimestamp(),
        });
      }),
    );
    await assertFails(getDoc(escalationRef));
    await assertSucceeds(
      getDoc(doc(adminDb(), 'escalations/escalation-1')),
    );

    await assertFails(
      setDoc(doc(customer, 'escalations/forged'), {
        requestId: 'escalate-1',
        customerId: 'customer-1',
        technicianId: null,
        requestStatus: 'pending',
        reason: 'Forged',
        requestedNextStep: 'None',
        notes: '',
        queue: 'emergency_support',
        status: 'open',
        createdAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });
});

describe('additional charge requests', () => {
  it('lets participants read charges but requires the trusted API for writes', async () => {
    await seed(
      'bookings/charge-job',
      baseBooking({
        status: 'in_progress',
        assignedTechnicianId: 'tech-1',
        estimatedTotalPaisa: 120000,
      }),
    );
    const charge = {
      id: 'charge-1',
      bookingId: 'charge-job',
      emergencyRequestId: null,
      customerId: 'customer-1',
      technicianId: 'tech-1',
      technicianName: 'Approved Technician',
      description: 'Replace damaged connector.',
      category: 'Parts & Materials',
      reason: 'The existing connector is cracked.',
      labourCostPaisa: 20000,
      materialCostPaisa: 30000,
      otherCostPaisa: 0,
      totalAmountPaisa: 50000,
      originalBookingAmountPaisa: 120000,
      currency: 'NPR',
      status: 'pending',
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
      respondedAt: null,
      respondedBy: null,
    };
    await seed('additional_charge_requests/charge-1', charge);

    await assertFails(
      setDoc(
        doc(userDb('tech-1'), 'additional_charge_requests/charge-2'),
        { ...charge, id: 'charge-2' },
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(userDb('tech-1'), 'additional_charge_requests'),
          where('technicianId', '==', 'tech-1'),
        ),
      ),
    );
    await assertSucceeds(
      getDocs(
        query(
          collection(userDb('customer-1'), 'additional_charge_requests'),
          where('customerId', '==', 'customer-1'),
        ),
      ),
    );
    await assertFails(
      getDoc(
        doc(
          userDb('customer-2'),
          'additional_charge_requests/charge-1',
        ),
      ),
    );
    const customerCharge = doc(
      userDb('customer-1'),
      'additional_charge_requests/charge-1',
    );
    await assertFails(
      updateDoc(customerCharge, {
        status: 'approved',
        updatedAt: serverTimestamp(),
        respondedAt: serverTimestamp(),
        respondedBy: 'customer-1',
      }),
    );
    await assertFails(
      updateDoc(
        doc(userDb('tech-1'), 'additional_charge_requests/charge-1'),
        { status: 'cancelled', updatedAt: serverTimestamp() },
      ),
    );
    await assertFails(
      updateDoc(customerCharge, { totalAmountPaisa: 999 }),
    );
  });

  it('denies customers and unrelated users access to a charge', async () => {
    await seed('additional_charge_requests/charge-1', {
      customerId: 'customer-1',
      technicianId: 'tech-1',
      status: 'pending',
    });
    await assertFails(
      getDoc(
        doc(userDb('customer-2'), 'additional_charge_requests/charge-1'),
      ),
    );
  });
});

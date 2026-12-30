import assert from 'node:assert/strict';
import { once } from 'node:events';
import { createServer as createNetServer } from 'node:net';
import { afterEach, describe, it } from 'node:test';

import { createApp, startServer } from '../src/server.js';

const allowedOrigins = ['https://app.fixio.test'];
const fieldValue = {
  serverTimestamp: () => ({ serverTimestamp: true }),
};
const servers = new Set();

class Snapshot {
  constructor(id, value) {
    this.id = id;
    this.exists = value != null;
    this.value = value == null ? undefined : structuredClone(value);
  }

  data() {
    return this.value == null ? undefined : structuredClone(this.value);
  }
}

class DocumentReference {
  constructor(db, collectionName, id) {
    this.db = db;
    this.collectionName = collectionName;
    this.id = id;
  }

  get() {
    return Promise.resolve(
      new Snapshot(this.id, this.db.getValue(this.collectionName, this.id)),
    );
  }

  set(value) {
    this.db.put(this.collectionName, this.id, value);
    return Promise.resolve();
  }

  collection(collectionName) {
    return this.db.collection(
      `${this.collectionName}/${this.id}/${collectionName}`,
    );
  }
}

class Query {
  constructor(db, collectionName, filters = [], cursor = null, pageLimit = Infinity) {
    this.db = db;
    this.collectionName = collectionName;
    this.filters = filters;
    this.cursor = cursor;
    this.pageLimit = pageLimit;
  }

  doc(id) {
    return new DocumentReference(this.db, this.collectionName, id);
  }

  add(value) {
    const id = `auto-${this.db.nextId++}`;
    this.db.put(this.collectionName, id, value);
    return Promise.resolve(new DocumentReference(this.db, this.collectionName, id));
  }

  where(field, operator, value) {
    return new Query(
      this.db,
      this.collectionName,
      [...this.filters, { field, operator, value }],
      this.cursor,
      this.pageLimit,
    );
  }

  orderBy() {
    return this;
  }

  startAfter(cursor) {
    return new Query(
      this.db,
      this.collectionName,
      this.filters,
      typeof cursor === 'string' ? cursor : cursor.id,
      this.pageLimit,
    );
  }

  limit(pageLimit) {
    return new Query(
      this.db,
      this.collectionName,
      this.filters,
      this.cursor,
      pageLimit,
    );
  }

  async get() {
    let documents = [
      ...(this.db.collections.get(this.collectionName) ?? new Map()),
    ]
      .filter(([, data]) =>
        this.filters.every(({ field, operator, value }) => {
          if (operator === '==') return data[field] === value;
          if (operator === 'array-contains') {
            return Array.isArray(data[field]) && data[field].includes(value);
          }
          throw new Error(`Unsupported query operator: ${operator}`);
        }),
      )
      .map(([id, data]) => new Snapshot(id, data))
      .sort((left, right) => left.id.localeCompare(right.id));

    if (this.cursor != null) {
      documents = documents.filter((document) => document.id > this.cursor);
    }
    documents = documents.slice(0, this.pageLimit);
    return {
      docs: documents,
      size: documents.length,
      empty: documents.length === 0,
    };
  }
}

class MemoryFirestore {
  constructor() {
    this.collections = new Map();
    this.nextId = 1;
  }

  collection(collectionName) {
    return new Query(this, collectionName);
  }

  put(collectionName, id, value) {
    if (!this.collections.has(collectionName)) {
      this.collections.set(collectionName, new Map());
    }
    this.collections.get(collectionName).set(id, structuredClone(value));
  }

  getValue(collectionName, id) {
    return this.collections.get(collectionName)?.get(id);
  }

  deleteValue(collectionName, id) {
    this.collections.get(collectionName)?.delete(id);
  }

  async runTransaction(work) {
    const writes = [];
    const transaction = {
      get: (reference) => reference.get(),
      update: (reference, value) => writes.push(['update', reference, value]),
      set: (reference, value) => writes.push(['set', reference, value]),
      delete: (reference) => writes.push(['delete', reference]),
    };
    const result = await work(transaction);
    for (const [operation, reference, value] of writes) {
      if (operation === 'delete') {
        this.deleteValue(reference.collectionName, reference.id);
        continue;
      }
      const current =
        this.getValue(reference.collectionName, reference.id) ?? {};
      if (!this.collections.has(reference.collectionName)) {
        this.collections.set(reference.collectionName, new Map());
      }
      this.collections.get(reference.collectionName).set(reference.id, {
        ...current,
        ...structuredClone(value),
      });
    }
    return result;
  }
}

function technician(overrides = {}) {
  return {
    uid: 'tech-1',
    name: 'Technician One',
    phone: '+977 9810000000',
    email: 'private@example.test',
    photoUrl: 'private-photo-url',
    serviceIds: ['plumbing'],
    workType: 'Independent Contractor',
    verificationStatus: 'approved',
    isAvailable: true,
    rating: 4.5,
    reviewCount: 12,
    experienceYears: 5,
    completedJobs: 20,
    latitude: 27.71,
    longitude: 85.3,
    serviceRadiusKm: 5,
    activeEmergencyRequestId: null,
    workingHours: Object.fromEntries(
      [
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
        'saturday',
        'sunday',
      ].map((day) => [
        day,
        { enabled: true, start: '09:00', end: '17:00' },
      ]),
    ),
    ...overrides,
  };
}

function emergencyRequest(overrides = {}) {
  return {
    customerId: 'customer-1',
    category: 'Burst Pipe / Flooding',
    status: 'pending',
    assignedTechnicianId: null,
    latitude: 27.7,
    longitude: 85.3,
    ...overrides,
  };
}

function regularBooking(overrides = {}) {
  return {
    customerId: 'customer-1',
    customerName: 'Customer One',
    serviceId: 'plumbing',
    serviceName: 'Plumbing',
    serviceTitle: 'Plumbing',
    category: 'Plumbing',
    latitude: 27.7,
    longitude: 85.3,
    appointmentDate: new Date('2027-01-15T00:00:00Z'),
    appointmentDateKey: '2027-01-15',
    appointmentTime: '10:00 AM',
    status: 'pending',
    assignedTechnicianId: null,
    offeredTechnicianIds: [],
    ...overrides,
  };
}

function createTestApp(db) {
  const uidByToken = new Map([
    ['customer-token', 'customer-1'],
    ['technician-token', 'tech-1'],
    ['other-technician-token', 'tech-2'],
    ['unapproved-technician-token', 'tech-unapproved'],
    ['other-token', 'customer-2'],
  ]);
  return createApp({
    allowedOrigins,
    db,
    fieldValue,
    verifyIdToken: async (token) => {
      if (token === 'invalid-token') {
        throw Object.assign(new Error('Invalid token'), {
          code: 'auth/invalid-id-token',
        });
      }
      if (token === 'expired-token') {
        throw Object.assign(new Error('Expired token'), {
          code: 'auth/id-token-expired',
        });
      }
      const uid = uidByToken.get(token);
      if (uid == null) {
        throw Object.assign(new Error('Invalid token'), {
          code: 'auth/invalid-id-token',
        });
      }
      return { uid };
    },
  });
}

async function withServer(app, callback) {
  const server = app.listen(0, '127.0.0.1');
  servers.add(server);
  await once(server, 'listening');
  const address = server.address();
  try {
    await callback(`http://127.0.0.1:${address.port}`);
  } finally {
    servers.delete(server);
    await new Promise((resolve, reject) => {
      server.close((error) => (error == null ? resolve() : reject(error)));
    });
  }
}

async function getAvailablePort() {
  const probe = createNetServer();
  probe.listen(0, '127.0.0.1');
  await once(probe, 'listening');
  const { port } = probe.address();
  await new Promise((resolve, reject) => {
    probe.close((error) => (error == null ? resolve() : reject(error)));
  });
  return port;
}

async function post(baseUrl, path, body, token = 'customer-token') {
  const response = await fetch(`${baseUrl}${path}`, {
    method: 'POST',
    headers: {
      ...(token == null ? {} : { Authorization: `Bearer ${token}` }),
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(body),
  });
  return { response, body: await response.json() };
}

afterEach(async () => {
  await Promise.all(
    [...servers].map(
      (server) =>
        new Promise((resolve) => {
          server.close(() => resolve());
        }),
    ),
  );
  servers.clear();
});

describe('Express API callable migrations', () => {
  it('lists only the authenticated approved technician active booking offers', async () => {
    const db = new MemoryFirestore();
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceRates: { plumbing: 1200 }, calloutFee: 250 }),
    );
    db.put(
      'technicians',
      'tech-2',
      technician({
        uid: 'tech-2',
        serviceRates: { plumbing: 1800 },
        calloutFee: 50,
      }),
    );
    db.put(
      'technicians',
      'tech-unapproved',
      technician({
        uid: 'tech-unapproved',
        verificationStatus: 'pending',
        isVerified: false,
      }),
    );
    db.put(
      'bookings',
      'offered-to-tech-1',
      regularBooking({
        offeredTechnicianIds: ['tech-1'],
        createdAt: new Date('2027-01-01T00:00:00Z'),
      }),
    );
    db.put(
      'bookings',
      'offered-to-tech-2',
      regularBooking({ offeredTechnicianIds: ['tech-2'] }),
    );
    db.put(
      'bookings',
      'already-assigned',
      regularBooking({
        assignedTechnicianId: 'tech-1',
        offeredTechnicianIds: ['tech-1'],
      }),
    );
    db.put(
      'bookings',
      'accepted',
      regularBooking({
        status: 'accepted',
        offeredTechnicianIds: ['tech-1'],
      }),
    );

    await withServer(createTestApp(db), async (baseUrl) => {
      const offers = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'technician-token',
      );
      assert.equal(offers.response.status, 200);
      assert.deepEqual(
        offers.body.bookings.map((booking) => booking.id),
        ['offered-to-tech-1'],
      );
      assert.equal(
        offers.body.bookings[0].appointmentDate,
        '2027-01-15T00:00:00.000Z',
      );
      assert.equal(
        offers.body.bookings[0].createdAt,
        '2027-01-01T00:00:00.000Z',
      );
      assert.equal(offers.body.bookings[0].estimatedTotalNpr, 1450);
      assert.equal(offers.body.bookings[0].estimatedCostBasis, 'service_rate');

      const otherTechnicianOffers = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'other-technician-token',
      );
      assert.equal(otherTechnicianOffers.response.status, 200);
      assert.equal(
        otherTechnicianOffers.body.bookings[0].estimatedTotalNpr,
        1850,
      );

      const unapproved = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'unapproved-technician-token',
      );
      assert.equal(unapproved.response.status, 403);
      assert.equal(unapproved.body.error.code, 'permission-denied');
    });
  });

  it('checks saved-technician slots against schedule and existing reservations', async () => {
    const db = new MemoryFirestore();
    db.put(
      'users/customer-1/favourites',
      'tech-1',
      { technicianId: 'tech-1' },
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceRates: { plumbing: 1000 } }),
    );
    db.put(
      'technicians',
      'tech-2',
      technician({
        uid: 'tech-2',
        activeEmergencyRequestId: 'active-emergency',
      }),
    );
    db.put('slot_reservations', 'tech-1_2027-01-15_11_30_am', {
      bookingId: 'existing-booking',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '11:30 AM',
    });
    db.put('pricing_rules', 'default', {
      enabled: true,
      travelFeePaisaPerKm: 100,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const result = await post(
        baseUrl,
        '/api/bookings/availability',
        {
          serviceId: 'plumbing',
          latitude: 27.7,
          longitude: 85.3,
          appointmentDateKey: '2027-01-15',
          appointmentTimes: ['10:00 AM', '11:30 AM', '05:30 PM'],
          preferredTechnicianId: 'tech-1',
        },
      );

      assert.equal(result.response.status, 200);
      assert.deepEqual(result.body.availableTimes, ['10:00 AM']);
      assert.deepEqual(result.body.savedTechnicianAvailableTimes, [
        '10:00 AM',
      ]);
      assert.equal(
        result.body.pricingEstimatesByTime['10:00 AM'].currency,
        'NPR',
      );
      assert.ok(
        result.body.pricingEstimatesByTime['10:00 AM'].minimumPaisa > 100000,
      );
      assert.match(
        result.body.unavailableReasons['11:30 AM'],
        /already have an appointment/i,
      );
      assert.match(
        result.body.unavailableReasons['05:30 PM'],
        /working at this time/i,
      );
    });
  });

  it('does not dispatch a booking to a technician with a reserved slot', async () => {
    const db = new MemoryFirestore();
    db.put('bookings', 'booking-1', regularBooking());
    db.put('technicians', 'tech-1', technician());
    db.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', name: 'Technician Two' }),
    );
    db.put('slot_reservations', 'tech-1_2027-01-15_10_00_am', {
      bookingId: 'another-booking',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const result = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
      );

      assert.equal(result.response.status, 200);
      assert.deepEqual(result.body, { status: 'offered', offeredCount: 1 });
      assert.deepEqual(
        db.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-2'],
      );
    });
  });

  it('quotes configured booking rules and snapshots the accepted estimate', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({
        offeredTechnicianIds: ['tech-1'],
        customerBudgetPaisa: 120000,
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceRates: { plumbing: 1000 } }),
    );
    db.put('pricing_rules', 'default', {
      enabled: true,
      travelFeePaisaPerKm: 100,
      urgencySurchargesPaisa: { standard: 50 },
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const offers = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'technician-token',
      );
      const offer = offers.body.bookings[0];
      assert.equal(offers.response.status, 200);
      assert.equal(offer.estimatedTotalPaisa, 100161);
      assert.equal(offer.pricingSnapshot.currency, 'NPR');
      assert.equal(offer.pricingSnapshot.totalPaisa, 100161);
      assert.equal(offer.pricingSnapshot.customerBudgetPaisa, 120000);
      assert.equal(offer.pricingSnapshot.withinBudget, true);

      const accepted = await post(
        baseUrl,
        '/api/bookings/accept',
        {
          bookingId: 'booking-1',
          expectedEstimateNpr: offer.estimatedTotalNpr,
        },
        'technician-token',
      );
      assert.equal(accepted.response.status, 200);
      const saved = db.getValue('bookings', 'booking-1');
      assert.equal(saved.estimatedTotalPaisa, 100161);
      assert.equal(saved.pricingSnapshot.totalPaisa, 100161);
      assert.equal(saved.pricingSnapshot.customerBudgetPaisa, 120000);
      assert.equal(saved.pricingSnapshot.withinBudget, true);
    });
  });

  it('offers a future booking to eligible technicians and atomically assigns the first acceptor', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({ estimatedTotalNpr: 1200 }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceRates: { plumbing: 1200 } }),
    );
    db.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', name: 'Technician Two' }),
    );
    db.put('additional_charge_requests', 'charge-1', {
      bookingId: 'booking-1',
      status: 'approved',
      totalAmount: 300,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const offered = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
      );
      assert.equal(offered.response.status, 200);
      assert.deepEqual(offered.body, { status: 'offered', offeredCount: 2 });
      assert.deepEqual(
        db.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-1', 'tech-2'],
      );

      const staleAcceptance = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-1', expectedEstimateNpr: 1199 },
        'technician-token',
      );
      assert.equal(staleAcceptance.response.status, 409);
      assert.equal(staleAcceptance.body.error.code, 'failed-precondition');
      assert.match(staleAcceptance.body.error.message, /estimate changed/i);
      assert.equal(
        db.getValue('bookings', 'booking-1').assignedTechnicianId,
        null,
      );

      const accepted = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-1', expectedEstimateNpr: 1200 },
        'technician-token',
      );
      assert.equal(accepted.response.status, 200);
      assert.equal(accepted.body.status, 'accepted');
      assert.equal(
        db.getValue('bookings', 'booking-1').assignedTechnicianId,
        'tech-1',
      );
      assert.equal(
        db.getValue('bookings', 'booking-1').status,
        'accepted',
      );
      assert.equal(
        db.getValue('bookings', 'booking-1').estimatedTotalNpr,
        1200,
      );
      assert.equal(
        db.getValue('bookings', 'booking-1').estimatedCostBasis,
        'service_rate',
      );
      assert.equal(
        db.getValue(
          'slot_reservations',
          'tech-1_2027-01-15_10_00_am',
        ).bookingId,
        'booking-1',
      );

      const repeatedAccept = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(repeatedAccept.response.status, 200);
      assert.equal(repeatedAccept.body.alreadyAccepted, true);

      const alreadyClaimed = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-1' },
        'other-technician-token',
      );
      assert.equal(alreadyClaimed.response.status, 409);
      assert.equal(
        db.getValue('bookings', 'booking-1').assignedTechnicianId,
        'tech-1',
      );

      const unauthorizedComplete = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'other-technician-token',
      );
      assert.equal(unauthorizedComplete.response.status, 403);

      const completed = await post(
        baseUrl,
        '/api/bookings/start',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(completed.response.status, 200);
      assert.equal(completed.body.status, 'in_progress');

      const completionSubmitted = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(completionSubmitted.response.status, 200);
      assert.equal(
        completionSubmitted.body.status,
        'completion_pending_customer',
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-1'),
        undefined,
      );

      const customerConfirmed = await post(
        baseUrl,
        '/api/bookings/confirm-completion',
        { bookingId: 'booking-1' },
      );
      assert.equal(customerConfirmed.response.status, 200);
      assert.equal(customerConfirmed.body.status, 'completed');
      assert.equal(db.getValue('bookings', 'booking-1').status, 'completed');
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmount,
        1500,
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmountPaisa,
        150000,
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-1').paymentStatus,
        'pending',
      );
      assert.equal(
        db.getValue(
          'slot_reservations',
          'tech-1_2027-01-15_10_00_am',
        ),
        undefined,
      );
      const repeatedCompletion = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(repeatedCompletion.response.status, 200);
      assert.equal(repeatedCompletion.body.alreadySubmitted, true);
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmount,
        1500,
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmountPaisa,
        150000,
      );
    });
  });

  it('accepts legacy assigned bookings only through the trusted API', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'legacy-assigned',
      regularBooking({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const response = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'legacy-assigned' },
        'technician-token',
      );

      assert.equal(response.response.status, 200);
      assert.equal(response.body.status, 'accepted');
      assert.equal(
        db.getValue('bookings', 'legacy-assigned').status,
        'accepted',
      );
      assert.equal(
        db.getValue(
          'slot_reservations',
          'tech-1_2027-01-15_10_00_am',
        ).bookingId,
        'legacy-assigned',
      );
    });
  });

  it('offers a saved technician first and releases fallback only when requested', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({ preferredTechnicianId: 'tech-2' }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', name: 'Technician Two' }),
    );
    db.put('users/customer-1/favourites', 'tech-2', {
      technicianId: 'tech-2',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const firstOffer = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
      );
      assert.equal(firstOffer.response.status, 200);
      assert.deepEqual(firstOffer.body, {
        status: 'offered',
        offeredCount: 1,
        preferredTechnicianStatus: 'waiting',
      });
      assert.deepEqual(
        db.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-2'],
      );
      const preferredTechnicianOffers = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'other-technician-token',
      );
      assert.equal(
        'preferredTechnicianId' in
          preferredTechnicianOffers.body.bookings[0],
        false,
      );

      const stillWaiting = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
      );
      assert.deepEqual(stillWaiting.body, firstOffer.body);

      const fallback = await post(
        baseUrl,
        '/api/bookings/dispatch',
        {
          bookingId: 'booking-1',
          releasePreferredTechnicianFallback: true,
        },
      );
      assert.equal(fallback.response.status, 200);
      assert.deepEqual(fallback.body, {
        status: 'offered',
        offeredCount: 2,
        preferredTechnicianStatus: 'fallback',
      });
      assert.deepEqual(
        db.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-2', 'tech-1'],
      );
      const fallbackTechnicianOffers = await post(
        baseUrl,
        '/api/bookings/offers',
        {},
        'technician-token',
      );
      assert.equal(
        'preferredTechnicianStatus' in
          fallbackTechnicianOffers.body.bookings[0],
        false,
      );
    });
  });

  it('falls back after a saved technician declines and when they are ineligible', async () => {
    const declineDb = new MemoryFirestore();
    declineDb.put(
      'bookings',
      'booking-1',
      regularBooking({ preferredTechnicianId: 'tech-2' }),
    );
    declineDb.put('technicians', 'tech-1', technician());
    declineDb.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', name: 'Technician Two' }),
    );
    declineDb.put('users/customer-1/favourites', 'tech-2', {
      technicianId: 'tech-2',
    });

    await withServer(createTestApp(declineDb), async (baseUrl) => {
      await post(baseUrl, '/api/bookings/dispatch', {
        bookingId: 'booking-1',
      });
      const declined = await post(
        baseUrl,
        '/api/bookings/decline',
        { bookingId: 'booking-1' },
        'other-technician-token',
      );
      assert.equal(declined.response.status, 200);
      assert.deepEqual(declined.body, {
        status: 'declined',
        bookingId: 'booking-1',
        fallbackDispatchStatus: 'offered',
      });
      assert.deepEqual(
        declineDb.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-1'],
      );
      assert.equal(
        declineDb.getValue('bookings', 'booking-1')
          .preferredTechnicianStatus,
        'declined',
      );
    });

    const unavailableDb = new MemoryFirestore();
    unavailableDb.put(
      'bookings',
      'booking-1',
      regularBooking({ preferredTechnicianId: 'tech-2' }),
    );
    unavailableDb.put('technicians', 'tech-1', technician());
    unavailableDb.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', isAvailable: false }),
    );
    unavailableDb.put('users/customer-1/favourites', 'tech-2', {
      technicianId: 'tech-2',
    });

    await withServer(createTestApp(unavailableDb), async (baseUrl) => {
      const fallback = await post(baseUrl, '/api/bookings/dispatch', {
        bookingId: 'booking-1',
      });
      assert.equal(fallback.response.status, 200);
      assert.deepEqual(fallback.body, {
        status: 'offered',
        offeredCount: 1,
        preferredTechnicianStatus: 'unavailable',
      });
      assert.deepEqual(
        unavailableDb.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-1'],
      );
    });

    const unsavedDb = new MemoryFirestore();
    unsavedDb.put(
      'bookings',
      'booking-1',
      regularBooking({ preferredTechnicianId: 'tech-2' }),
    );
    unsavedDb.put('technicians', 'tech-1', technician());
    unsavedDb.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', name: 'Technician Two' }),
    );

    await withServer(createTestApp(unsavedDb), async (baseUrl) => {
      const fallback = await post(baseUrl, '/api/bookings/dispatch', {
        bookingId: 'booking-1',
      });
      assert.equal(fallback.response.status, 200);
      assert.deepEqual(fallback.body, {
        status: 'offered',
        offeredCount: 2,
        preferredTechnicianStatus: 'not_saved',
      });
      assert.deepEqual(
        unsavedDb.getValue('bookings', 'booking-1').offeredTechnicianIds,
        ['tech-1', 'tech-2'],
      );
    });
  });

  it('keeps unmatched bookings pending and denies technicians outside the offer list', async () => {
    const db = new MemoryFirestore();
    db.put('bookings', 'booking-1', regularBooking());
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceIds: ['electrical'] }),
    );

    await withServer(createTestApp(db), async (baseUrl) => {
      const noMatch = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
      );
      assert.equal(noMatch.response.status, 200);
      assert.equal(noMatch.body.status, 'no_eligible_technician');
      assert.equal(db.getValue('bookings', 'booking-1').status, 'pending');
      assert.equal(
        db.getValue('bookings', 'booking-1').assignedTechnicianId,
        null,
      );

      db.put('bookings', 'booking-2', regularBooking({
        offeredTechnicianIds: ['tech-1'],
      }));
      const notOffered = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-2' },
        'other-technician-token',
      );
      assert.equal(notOffered.response.status, 403);
      assert.equal(db.getValue('bookings', 'booking-2').status, 'pending');

      const wrongCustomer = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-1' },
        'other-token',
      );
      assert.equal(wrongCustomer.response.status, 403);
    });
  });

  it('declines a regular offer once and excludes that technician from future offers', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-decline',
      regularBooking({
        offeredTechnicianIds: ['tech-1', 'tech-2'],
      }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('technicians', 'tech-2', technician({ uid: 'tech-2' }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const declined = await post(
        baseUrl,
        '/api/bookings/decline',
        { bookingId: 'booking-decline' },
        'technician-token',
      );
      assert.equal(declined.response.status, 200);
      assert.deepEqual(declined.body, {
        status: 'declined',
        bookingId: 'booking-decline',
      });
      assert.deepEqual(
        db.getValue('bookings', 'booking-decline').declinedTechnicianIds,
        ['tech-1'],
      );
      assert.deepEqual(
        db.getValue('bookings', 'booking-decline').offeredTechnicianIds,
        ['tech-2'],
      );
      const dispatch = await post(
        baseUrl,
        '/api/bookings/dispatch',
        { bookingId: 'booking-decline' },
      );
      assert.equal(dispatch.response.status, 200);
      assert.deepEqual(
        db.getValue('bookings', 'booking-decline').offeredTechnicianIds,
        ['tech-2'],
      );
      const acceptedByAnotherTechnician = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-decline' },
        'other-technician-token',
      );
      assert.equal(acceptedByAnotherTechnician.response.status, 200);
      assert.equal(acceptedByAnotherTechnician.body.status, 'accepted');
      const retriedDecline = await post(
        baseUrl,
        '/api/bookings/decline',
        { bookingId: 'booking-decline' },
        'technician-token',
      );
      assert.equal(retriedDecline.response.status, 200);
      assert.equal(retriedDecline.body.alreadyDeclined, true);
      assert.equal(
        db.getValue('bookings', 'booking-decline').assignedTechnicianId,
        'tech-2',
      );
    });
  });

  it('reports conflicts and atomically reschedules or cancels an assigned booking', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-conflict',
      regularBooking({
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('slot_reservations', 'tech-1_2027-01-15_10_00_am', {
      bookingId: 'booking-conflict',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const report = await post(
        baseUrl,
        '/api/bookings/conflict',
        {
          bookingId: 'booking-conflict',
          reason: 'A previous appointment is taking longer than expected.',
          proposedDateKey: '2027-01-16',
          proposedTime: '11:30 AM',
        },
        'technician-token',
      );
      assert.equal(report.response.status, 200);
      assert.equal(report.body.status, 'pending_customer_response');
      assert.equal(
        db.getValue('bookings', 'booking-conflict')
          .schedulingConflictStatus,
        'pending_customer_response',
      );
      assert.equal(
        db.getValue(
          'scheduling_conflicts',
          db.getValue('bookings', 'booking-conflict').schedulingConflictId,
        ).status,
        'pending_customer_response',
      );

      const rescheduled = await post(
        baseUrl,
        '/api/bookings/reschedule',
        {
          bookingId: 'booking-conflict',
          appointmentDateKey: '2027-01-16',
          appointmentTime: '11:30 AM',
          reason: 'Accepted the technician’s proposed time.',
        },
      );
      assert.equal(rescheduled.response.status, 200);
      assert.equal(rescheduled.body.status, 'rescheduled');
      assert.equal(
        db.getValue('bookings', 'booking-conflict').status,
        'accepted',
      );
      assert.equal(
        db.getValue('bookings', 'booking-conflict').appointmentDateKey,
        '2027-01-16',
      );
      assert.equal(
        db.getValue('bookings', 'booking-conflict')
          .schedulingConflictStatus,
        'rescheduled',
      );
      assert.equal(
        db.getValue('slot_reservations', 'tech-1_2027-01-15_10_00_am'),
        undefined,
      );
      assert.equal(
        db.getValue('slot_reservations', 'tech-1_2027-01-16_11_30_am')
          .bookingId,
        'booking-conflict',
      );
      assert.equal(
        db.getValue(
          'scheduling_conflicts',
          db.getValue('bookings', 'booking-conflict').schedulingConflictId,
        ).status,
        'rescheduled',
      );

      const cancelled = await post(
        baseUrl,
        '/api/bookings/cancel',
        { bookingId: 'booking-conflict', reason: 'Customer changed plans.' },
      );
      assert.equal(cancelled.response.status, 200);
      assert.equal(cancelled.body.status, 'cancelled');
      assert.equal(
        db.getValue('bookings', 'booking-conflict').status,
        'cancelled',
      );
      assert.equal(
        db.getValue('slot_reservations', 'tech-1_2027-01-16_11_30_am'),
        undefined,
      );
      assert.equal(
        db.getValue(
          'scheduling_conflicts',
          db.getValue('bookings', 'booking-conflict').schedulingConflictId,
        ).status,
        'cancelled',
      );
    });
  });

  it('accepts or rejects a scheduling proposal through the trusted workflow', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-proposal-accept',
      regularBooking({ status: 'accepted', assignedTechnicianId: 'tech-1' }),
    );
    db.put(
      'bookings',
      'booking-proposal-reject',
      regularBooking({ status: 'accepted', assignedTechnicianId: 'tech-1' }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('slot_reservations', 'old-accept-slot', {
      bookingId: 'booking-proposal-accept',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });
    db.put('slot_reservations', 'old-reject-slot', {
      bookingId: 'booking-proposal-reject',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      for (const bookingId of [
        'booking-proposal-accept',
        'booking-proposal-reject',
      ]) {
        const reported = await post(
          baseUrl,
          '/api/bookings/conflict',
          {
            bookingId,
            reason: 'A previous appointment is taking longer than expected.',
            proposedDateKey: '2027-01-16',
            proposedTime: '11:30 AM',
          },
          'technician-token',
        );
        assert.equal(reported.response.status, 200);
      }

      const acceptedId = db.getValue(
        'bookings',
        'booking-proposal-accept',
      ).schedulingConflictId;
      const accepted = await post(
        baseUrl,
        '/api/bookings/conflict/respond',
        { bookingId: 'booking-proposal-accept', decision: 'accept' },
      );
      assert.equal(accepted.response.status, 200);
      assert.equal(accepted.body.status, 'accepted');
      assert.equal(
        db.getValue('bookings', 'booking-proposal-accept').appointmentDateKey,
        '2027-01-16',
      );
      assert.equal(
        db.getValue('scheduling_conflicts', acceptedId).status,
        'accepted',
      );
      assert.equal(
        db.getValue('slot_reservations', 'old-accept-slot'),
        undefined,
      );
      assert.equal(
        db.getValue(
          'slot_reservations',
          'tech-1_2027-01-16_11_30_am',
        ).bookingId,
        'booking-proposal-accept',
      );

      const rejectedId = db.getValue(
        'bookings',
        'booking-proposal-reject',
      ).schedulingConflictId;
      const rejected = await post(
        baseUrl,
        '/api/bookings/conflict/respond',
        { bookingId: 'booking-proposal-reject', decision: 'reject' },
      );
      assert.equal(rejected.response.status, 200);
      assert.equal(rejected.body.status, 'rejected');
      assert.equal(
        db.getValue('bookings', 'booking-proposal-reject').appointmentDateKey,
        '2027-01-15',
      );
      assert.equal(
        db.getValue('bookings', 'booking-proposal-reject')
          .schedulingConflictStatus,
        'rejected',
      );
      assert.equal(
        db.getValue('scheduling_conflicts', rejectedId).status,
        'rejected',
      );
      assert.equal(
        db.getValue('slot_reservations', 'old-reject-slot').bookingId,
        'booking-proposal-reject',
      );
    });
  });

  it('rechecks proposal ownership and slot availability before accepting', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-proposal-race',
      regularBooking({ status: 'accepted', assignedTechnicianId: 'tech-1' }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('slot_reservations', 'old-slot', {
      bookingId: 'booking-proposal-race',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const reported = await post(
        baseUrl,
        '/api/bookings/conflict',
        {
          bookingId: 'booking-proposal-race',
          reason: 'A previous appointment is taking longer than expected.',
          proposedDateKey: '2027-01-16',
          proposedTime: '11:30 AM',
        },
        'technician-token',
      );
      assert.equal(reported.response.status, 200);

      const unauthorized = await post(
        baseUrl,
        '/api/bookings/conflict/respond',
        { bookingId: 'booking-proposal-race', decision: 'accept' },
        'other-token',
      );
      assert.equal(unauthorized.response.status, 403);

      db.put(
        'slot_reservations',
        'tech-1_2027-01-16_11_30_am',
        {
          bookingId: 'another-booking',
          technicianId: 'tech-1',
          date: '2027-01-16',
          time: '11:30 AM',
        },
      );
      const unavailable = await post(
        baseUrl,
        '/api/bookings/conflict/respond',
        { bookingId: 'booking-proposal-race', decision: 'accept' },
      );
      assert.equal(unavailable.response.status, 409);
      assert.equal(
        db.getValue('bookings', 'booking-proposal-race').appointmentDateKey,
        '2027-01-15',
      );
      assert.equal(db.getValue('slot_reservations', 'old-slot').bookingId, 'booking-proposal-race');
      assert.equal(
        db.getValue('bookings', 'booking-proposal-race')
          .schedulingConflictStatus,
        'pending_customer_response',
      );
    });
  });

  it('requires technician and customer confirmation before completion is final', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-mutual-completion',
      regularBooking({
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
        estimatedTotalNpr: 1200,
        estimatedTotalPaisa: 120000,
      }),
    );
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const start = await post(
        baseUrl,
        '/api/bookings/start',
        { bookingId: 'booking-mutual-completion' },
        'technician-token',
      );
      assert.equal(start.response.status, 200);
      assert.equal(start.body.status, 'in_progress');

      const submitted = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-mutual-completion' },
        'technician-token',
      );
      assert.equal(submitted.response.status, 200);
      assert.equal(submitted.body.status, 'completion_pending_customer');
      assert.equal(
        db.getValue('bookings', 'booking-mutual-completion')
          .customerCompleted,
        undefined,
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-mutual-completion'),
        undefined,
      );

      const unauthorized = await post(
        baseUrl,
        '/api/bookings/confirm-completion',
        { bookingId: 'booking-mutual-completion' },
        'other-token',
      );
      assert.equal(unauthorized.response.status, 403);

      const confirmed = await post(
        baseUrl,
        '/api/bookings/confirm-completion',
        { bookingId: 'booking-mutual-completion' },
      );
      assert.equal(confirmed.response.status, 200);
      assert.equal(confirmed.body.status, 'completed');
      assert.equal(
        db.getValue('bookings', 'booking-mutual-completion')
          .technicianCompleted,
        true,
      );
      assert.equal(
        db.getValue('bookings', 'booking-mutual-completion').customerCompleted,
        true,
      );
      assert.equal(
        db.getValue('payments', 'booking_booking-mutual-completion')
          .paymentStatus,
        'pending',
      );

      const repeated = await post(
        baseUrl,
        '/api/bookings/confirm-completion',
        { bookingId: 'booking-mutual-completion' },
      );
      assert.equal(repeated.response.status, 200);
      assert.equal(repeated.body.alreadyConfirmed, true);
      const customerEvents = [
        ...(db.collections.get('users/customer-1/notifications')?.values() ??
          []),
      ].map((notification) => notification.eventType);
      const technicianEvents = [
        ...(db.collections.get('users/tech-1/notifications')?.values() ?? []),
      ].map((notification) => notification.eventType);
      assert.ok(customerEvents.includes('booking_started'));
      assert.ok(customerEvents.includes('booking_completion_submitted'));
      assert.ok(technicianEvents.includes('booking_completion_confirmed'));
    });
  });

  it('records customer disputes without finalizing payment', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-dispute',
      regularBooking({
        status: 'in_progress',
        assignedTechnicianId: 'tech-1',
        estimatedTotalNpr: 1200,
        estimatedTotalPaisa: 120000,
      }),
    );
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const submitted = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-dispute' },
        'technician-token',
      );
      assert.equal(submitted.response.status, 200);
      const disputed = await post(
        baseUrl,
        '/api/bookings/dispute-completion',
        {
          bookingId: 'booking-dispute',
          reason: 'The repair is still leaking after the technician left.',
        },
      );
      assert.equal(disputed.response.status, 200);
      assert.equal(disputed.body.status, 'disputed');
      assert.equal(db.getValue('bookings', 'booking-dispute').status, 'disputed');
      assert.equal(db.getValue('payments', 'booking_booking-dispute'), undefined);
    });
  });

  it('returns final payable amount only to a booking participant', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-payment-summary',
      regularBooking({
        status: 'completed',
        customerCompleted: true,
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put('payments', 'booking_booking-payment-summary', {
      grossAmountPaisa: 157500,
      paymentStatus: 'pending',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const customer = await post(
        baseUrl,
        '/api/bookings/payment-summary',
        { bookingId: 'booking-payment-summary' },
      );
      assert.equal(customer.response.status, 200);
      assert.deepEqual(customer.body.payment, {
        grossAmountPaisa: 157500,
        paymentStatus: 'pending',
      });

      const technician = await post(
        baseUrl,
        '/api/bookings/payment-summary',
        { bookingId: 'booking-payment-summary' },
        'technician-token',
      );
      assert.equal(technician.response.status, 200);

      const unrelatedUser = await post(
        baseUrl,
        '/api/bookings/payment-summary',
        { bookingId: 'booking-payment-summary' },
        'other-token',
      );
      assert.equal(unrelatedUser.response.status, 403);
    });
  });

  it('rejects an occupied replacement slot without changing the assignment', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-reschedule',
      regularBooking({
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('slot_reservations', 'old-slot', {
      bookingId: 'booking-reschedule',
      technicianId: 'tech-1',
      date: '2027-01-15',
      time: '10:00 AM',
    });
    db.put(
      'slot_reservations',
      'tech-1_2027-01-16_11_30_am',
      {
        bookingId: 'another-booking',
        technicianId: 'tech-1',
        date: '2027-01-16',
        time: '11:30 AM',
      },
    );

    await withServer(createTestApp(db), async (baseUrl) => {
      const response = await post(
        baseUrl,
        '/api/bookings/reschedule',
        {
          bookingId: 'booking-reschedule',
          appointmentDateKey: '2027-01-16',
          appointmentTime: '11:30 AM',
          reason: 'Choose another slot.',
        },
      );
      assert.equal(response.response.status, 409);
      assert.match(response.body.error.message, /already booked/i);
      assert.equal(
        db.getValue('bookings', 'booking-reschedule').appointmentDateKey,
        '2027-01-15',
      );
      assert.equal(db.getValue('slot_reservations', 'old-slot').bookingId, 'booking-reschedule');
    });
  });

  it('creates and approves additional charges through trusted transactions', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
        estimatedTotalNpr: 1200,
        estimatedTotalPaisa: 120000,
      }),
    );
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const proposed = await post(baseUrl, '/api/additional-charges/request', {
        chargeId: 'charge-1',
        bookingId: 'booking-1',
        description: 'Replace damaged connector.',
        category: 'Parts & Materials',
        reason: 'The existing connector is cracked.',
        labourCostPaisa: 20000,
        materialCostPaisa: 30000,
        otherCostPaisa: 0,
        totalAmountPaisa: 50000,
      }, 'technician-token');
      assert.equal(proposed.response.status, 200);
      assert.equal(proposed.body.status, 'pending');
      const charge = db.getValue('additional_charge_requests', 'charge-1');
      assert.equal(charge.customerId, 'customer-1');
      assert.equal(charge.technicianId, 'tech-1');
      assert.equal(charge.originalBookingAmountPaisa, 120000);
      assert.equal(charge.totalAmountPaisa, 50000);
      assert.equal('totalAmount' in charge, false);
      assert.equal(
        db.getValue(
          'users/customer-1/notifications',
          'charge-charge-1-requested',
        ).eventType,
        'additional_charge_requested',
      );

      const duplicate = await post(
        baseUrl,
        '/api/additional-charges/request',
        {
          chargeId: 'charge-2',
          bookingId: 'booking-1',
          description: 'A second charge.',
          category: 'Parts & Materials',
          reason: 'Additional work.',
          labourCostPaisa: 100,
          materialCostPaisa: 0,
          otherCostPaisa: 0,
          totalAmountPaisa: 100,
        },
        'technician-token',
      );
      assert.equal(duplicate.response.status, 409);

      const denied = await post(
        baseUrl,
        '/api/additional-charges/respond',
        { requestId: 'charge-1', status: 'approved' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);

      const approved = await post(
        baseUrl,
        '/api/additional-charges/respond',
        { requestId: 'charge-1', status: 'approved' },
      );
      assert.equal(approved.response.status, 200);
      assert.equal(approved.body.status, 'approved');
      assert.equal(
        db.getValue(
          'users/tech-1/notifications',
          'charge-charge-1-approved',
        ).eventType,
        'additional_charge_approved',
      );

      const started = await post(
        baseUrl,
        '/api/bookings/start',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(started.response.status, 200);
      const completionSubmitted = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(completionSubmitted.response.status, 200);
      const customerConfirmed = await post(
        baseUrl,
        '/api/bookings/confirm-completion',
        { bookingId: 'booking-1' },
      );
      assert.equal(customerConfirmed.response.status, 200);
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmountPaisa,
        170000,
      );
    });
  });

  it('allows only the requesting technician to cancel a pending charge', async () => {
    const db = new MemoryFirestore();
    db.put('additional_charge_requests', 'charge-1', {
      bookingId: 'booking-1',
      customerId: 'customer-1',
      technicianId: 'tech-1',
      status: 'pending',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/additional-charges/cancel',
        { requestId: 'charge-1' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);

      const cancelled = await post(
        baseUrl,
        '/api/additional-charges/cancel',
        { requestId: 'charge-1' },
        'technician-token',
      );
      assert.equal(cancelled.response.status, 200);
      assert.equal(
        db.getValue('additional_charge_requests', 'charge-1').status,
        'cancelled',
      );
      assert.equal(
        db.getValue(
          'users/customer-1/notifications',
          'charge-charge-1-cancelled',
        ).eventType,
        'additional_charge_cancelled',
      );
    });
  });

  it('rejects job completion while an additional charge is awaiting approval', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({ status: 'accepted', assignedTechnicianId: 'tech-1' }),
    );
    db.put('technicians', 'tech-1', technician());
    db.put('additional_charge_requests', 'charge-1', {
      bookingId: 'booking-1',
      status: 'pending',
      totalAmountPaisa: 100,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const started = await post(
        baseUrl,
        '/api/bookings/start',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(started.response.status, 200);
      const completed = await post(
        baseUrl,
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(completed.response.status, 409);
      assert.match(completed.body.error.message, /resolve pending additional charge/i);
      assert.equal(db.getValue('bookings', 'booking-1').status, 'in_progress');
      assert.equal(db.getValue('payments', 'booking_booking-1'), undefined);
    });
  });

  it('rejects additional-charge amounts that are not whole paisa values', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({ status: 'accepted', assignedTechnicianId: 'tech-1' }),
    );
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const result = await post(
        baseUrl,
        '/api/additional-charges/request',
        {
          chargeId: 'charge-fraction',
          bookingId: 'booking-1',
          description: 'Replace damaged connector.',
          category: 'Parts & Materials',
          reason: 'The existing connector is cracked.',
          labourCostPaisa: 100.5,
          materialCostPaisa: 0,
          otherCostPaisa: 0,
          totalAmountPaisa: 100.5,
        },
        'technician-token',
      );

      assert.equal(result.response.status, 400);
      assert.equal(result.body.error.code, 'invalid-argument');
      assert.equal(
        db.getValue('additional_charge_requests', 'charge-fraction'),
        undefined,
      );
    });
  });

  it('returns a trusted emergency estimate from eligible technicians', async () => {
    const db = new MemoryFirestore();
    db.put(
      'technicians',
      'tech-1',
      technician({ serviceRates: { plumbing: 1200 }, calloutFee: 250 }),
    );

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(baseUrl, '/api/emergency/quote', {
        category: 'Burst Pipe / Flooding',
        latitude: 27.7,
        longitude: 85.3,
      });
      assert.equal(response.status, 200);
      assert.equal(body.status, 'available');
      assert.equal(body.currency, 'NPR');
      assert.equal(body.minimumPaisa, 145000);
      assert.equal(body.maximumPaisa, 145000);
      assert.equal(body.distanceMethod, 'straight_line_approximation');
      const quote = db.getValue('pricing_quotes', body.quoteId);
      assert.equal(quote.customerId, 'customer-1');
      assert.equal(quote.minimumPaisa, body.minimumPaisa);
      assert.equal(quote.category, 'Burst Pipe / Flooding');
      assert.deepEqual(
        body.componentBreakdown.map(
          ({ key, minimumPaisa, maximumPaisa }) => [
            key,
            minimumPaisa,
            maximumPaisa,
          ],
        ),
        [
          ['base_service', 120000, 120000],
          ['callout_fee', 25000, 25000],
        ],
      );
    });
  });

  it('requires Firebase authentication on all twenty-seven endpoints', async () => {
    const endpoints = [
      ['/api/additional-charges/request', {}],
      ['/api/additional-charges/respond', {}],
      ['/api/additional-charges/cancel', {}],
      ['/api/emergency/quote', {
        category: 'plumbing',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/dispatch', { requestId: 'request-1' }],
      ['/api/emergency/price-confirmation', {
        requestId: 'request-1',
        decision: 'accept',
      }],
      ['/api/emergency/status', { requestId: 'request-1', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 5 }],
      ['/api/emergency/decline', { requestId: 'request-1' }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/location/stop', { requestId: 'request-1' }],
      ['/api/emergency/cancel', { requestId: 'request-1' }],
      ['/api/bookings/dispatch', { bookingId: 'booking-1' }],
      ['/api/bookings/availability', {}],
      ['/api/bookings/offers', {}],
      ['/api/bookings/accept', { bookingId: 'booking-1' }],
      ['/api/bookings/decline', { bookingId: 'booking-1' }],
      ['/api/bookings/reschedule', { bookingId: 'booking-1' }],
      ['/api/bookings/cancel', { bookingId: 'booking-1' }],
      ['/api/bookings/conflict', { bookingId: 'booking-1' }],
      ['/api/bookings/conflict/respond', {
        bookingId: 'booking-1',
        decision: 'accept',
      }],
      ['/api/bookings/complete', { bookingId: 'booking-1' }],
      ['/api/bookings/start', { bookingId: 'booking-1' }],
      ['/api/bookings/confirm-completion', { bookingId: 'booking-1' }],
      ['/api/bookings/dispute-completion', { bookingId: 'booking-1' }],
      ['/api/technicians/discover', {}],
      ['/api/technicians/assigned-profile', {
        emergencyRequestId: 'request-1',
        technicianId: 'tech-1',
      }],
    ];

    await withServer(createTestApp(new MemoryFirestore()), async (baseUrl) => {
      for (const [path, body] of endpoints) {
        const { response, body: result } = await post(baseUrl, path, body, null);
        assert.equal(response.status, 401, path);
        assert.equal(result.error.code, 'unauthenticated', path);
      }
    });
  });

  it('rejects invalid and expired Firebase tokens on all twenty-seven endpoints', async () => {
    const endpoints = [
      ['/api/additional-charges/request', {}],
      ['/api/additional-charges/respond', {}],
      ['/api/additional-charges/cancel', {}],
      ['/api/emergency/quote', {
        category: 'plumbing',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/dispatch', { requestId: 'request-1' }],
      ['/api/emergency/price-confirmation', {
        requestId: 'request-1',
        decision: 'accept',
      }],
      ['/api/emergency/status', { requestId: 'request-1', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 5 }],
      ['/api/emergency/decline', { requestId: 'request-1' }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/location/stop', { requestId: 'request-1' }],
      ['/api/emergency/cancel', { requestId: 'request-1' }],
      ['/api/bookings/dispatch', { bookingId: 'booking-1' }],
      ['/api/bookings/availability', {}],
      ['/api/bookings/offers', {}],
      ['/api/bookings/accept', { bookingId: 'booking-1' }],
      ['/api/bookings/decline', { bookingId: 'booking-1' }],
      ['/api/bookings/reschedule', { bookingId: 'booking-1' }],
      ['/api/bookings/cancel', { bookingId: 'booking-1' }],
      ['/api/bookings/conflict', { bookingId: 'booking-1' }],
      ['/api/bookings/conflict/respond', {
        bookingId: 'booking-1',
        decision: 'accept',
      }],
      ['/api/bookings/complete', { bookingId: 'booking-1' }],
      ['/api/bookings/start', { bookingId: 'booking-1' }],
      ['/api/bookings/confirm-completion', { bookingId: 'booking-1' }],
      ['/api/bookings/dispute-completion', { bookingId: 'booking-1' }],
      ['/api/technicians/discover', {}],
      ['/api/technicians/assigned-profile', {
        emergencyRequestId: 'request-1',
        technicianId: 'tech-1',
      }],
    ];

    await withServer(createTestApp(new MemoryFirestore()), async (baseUrl) => {
      for (const token of ['invalid-token', 'expired-token']) {
        for (const [path, body] of endpoints) {
          const { response, body: result } = await post(
            baseUrl,
            path,
            body,
            token,
          );
          assert.equal(response.status, 401, `${token} ${path}`);
          assert.equal(result.error.code, 'unauthenticated', `${token} ${path}`);
        }
      }
    });
  });

  it('rejects invalid input on endpoints with validated request fields', async () => {
    const endpoints = [
      ['/api/additional-charges/request', {
        chargeId: '',
        bookingId: 'booking-1',
        description: '',
        reason: '',
        category: 'Parts',
        labourCostPaisa: -1,
        materialCostPaisa: 0,
        otherCostPaisa: 0,
        totalAmountPaisa: -1,
      }],
      ['/api/additional-charges/respond', {
        requestId: '',
        status: 'approved',
      }],
      ['/api/additional-charges/cancel', { requestId: '' }],
      ['/api/emergency/quote', {
        category: 'unsupported',
        latitude: 91,
        longitude: 0,
      }],
      ['/api/emergency/dispatch', { requestId: '' }],
      ['/api/emergency/price-confirmation', {
        requestId: '',
        decision: 'ignore',
      }],
      ['/api/emergency/status', { requestId: '', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 6 }],
      ['/api/emergency/decline', { requestId: '' }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 91,
        longitude: 0,
      }],
      ['/api/emergency/location/stop', {}],
      ['/api/emergency/cancel', { requestId: '' }],
      ['/api/bookings/dispatch', { bookingId: '' }],
      ['/api/bookings/availability', {
        serviceId: 'invalid',
        latitude: 91,
        longitude: 0,
        appointmentDateKey: '2027-02-30',
        appointmentTimes: [],
      }],
      ['/api/bookings/accept', { bookingId: '' }],
      ['/api/bookings/decline', { bookingId: '' }],
      ['/api/bookings/reschedule', {
        bookingId: '',
        appointmentDateKey: '2027-02-20',
        appointmentTime: '11:00 AM',
      }],
      ['/api/bookings/cancel', { bookingId: '' }],
      ['/api/bookings/conflict', { bookingId: '' }],
      ['/api/bookings/conflict/respond', {
        bookingId: '',
        decision: 'maybe',
      }],
      ['/api/bookings/complete', { bookingId: '' }],
      ['/api/bookings/start', { bookingId: '' }],
      ['/api/bookings/confirm-completion', { bookingId: '' }],
      ['/api/bookings/dispute-completion', {
        bookingId: '',
        reason: 'Too short',
      }],
      ['/api/technicians/discover', { pageSize: 21 }],
      ['/api/technicians/assigned-profile', { technicianId: 'tech-1' }],
    ];

    await withServer(createTestApp(new MemoryFirestore()), async (baseUrl) => {
      for (const [path, body] of endpoints) {
        const { response, body: result } = await post(baseUrl, path, body);
        assert.equal(response.status, 400, path);
        assert.equal(result.error.code, 'invalid-argument', path);
      }
    });
  });

  it('dispatches only for the token owner and ignores body-supplied identity', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest());
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'request-1', uid: 'customer-1' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);
      assert.equal(denied.body.error.code, 'permission-denied');

      const assigned = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'request-1', uid: 'customer-2' },
      );
      assert.equal(assigned.response.status, 200);
      assert.deepEqual(assigned.body, {
        status: 'assigned',
        technicianId: 'tech-1',
      });
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        'request-1',
      );
      assert.equal(db.getValue('technicians', 'tech-1').isAvailable, true);
    });
  });

  it('dispatches to an eligible technician with a legacy service label', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest());
    db.put('technicians', 'tech-1', technician({
      serviceIds: ['Pipe Repair'],
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'request-1' },
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body, { status: 'assigned', technicianId: 'tech-1' });
    });
  });

  it('requires customer confirmation when emergency assignment exceeds the quote', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'priced-request', emergencyRequest({
      pricingQuoteId: 'quote-1',
    }));
    db.put('pricing_quotes', 'quote-1', {
      customerId: 'customer-1',
      category: 'Burst Pipe / Flooding',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      status: 'available',
      currency: 'NPR',
      minimumPaisa: 5000,
      maximumPaisa: 10000,
      expiresAt: new Date(Date.now() + 60 * 60 * 1000),
    });
    db.put('technicians', 'tech-1', technician({
      serviceRates: { plumbing: 1200 },
      calloutFee: 250,
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const dispatched = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'priced-request' },
      );
      assert.equal(dispatched.response.status, 200);
      assert.deepEqual(dispatched.body, {
        status: 'price_confirmation_required',
        technicianId: 'tech-1',
      });
      const pending = db.getValue('emergency_requests', 'priced-request');
      assert.equal(pending.status, 'pending_price_confirmation');
      assert.equal(pending.pendingPricingSnapshot.totalPaisa, 145000);
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        null,
      );

      db.put('technicians', 'tech-1', technician({
        serviceRates: { plumbing: 1300 },
        calloutFee: 250,
      }));
      const assigned = await post(
        baseUrl,
        '/api/emergency/price-confirmation',
        { requestId: 'priced-request', decision: 'accept' },
      );
      assert.equal(assigned.response.status, 200);
      assert.deepEqual(assigned.body, { status: 'price_changed' });
      assert.equal(
        db.getValue('emergency_requests', 'priced-request')
          .pendingPricingSnapshot.totalPaisa,
        155000,
      );

      const confirmed = await post(
        baseUrl,
        '/api/emergency/price-confirmation',
        { requestId: 'priced-request', decision: 'accept' },
      );
      assert.equal(confirmed.response.status, 200);
      assert.deepEqual(confirmed.body, { status: 'assigned' });
      const request = db.getValue('emergency_requests', 'priced-request');
      assert.equal(request.status, 'assigned');
      assert.equal(request.assignedTechnicianId, 'tech-1');
      assert.equal(request.estimatedCostPaisa, 155000);
      assert.equal(db.getValue('pricing_quotes', 'quote-1').status, 'consumed');
      assert.equal(
        db.getValue('pricing_quotes', 'quote-1').requestId,
        'priced-request',
      );
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        'priced-request',
      );
      db.put(
        'emergency_requests',
        'replayed-request',
        emergencyRequest({ pricingQuoteId: 'quote-1' }),
      );
      const replayed = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'replayed-request' },
      );
      assert.equal(replayed.body.status, 'invalid_pricing_quote');
      assert.equal(
        db.getValue('emergency_requests', 'replayed-request')
          .assignedTechnicianId,
        null,
      );
    });
  });

  it('does not let another customer decide on a pending emergency price', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'priced-request', emergencyRequest({
      status: 'pending_price_confirmation',
      pricingQuoteId: 'quote-1',
      pendingPriceTechnicianId: 'tech-1',
      pendingPricingSnapshot: { totalPaisa: 10000 },
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/emergency/price-confirmation',
        { requestId: 'priced-request', decision: 'accept' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);
      assert.equal(
        db.getValue('emergency_requests', 'priced-request').status,
        'pending_price_confirmation',
      );
    });
  });

  it('declines the price proposal and redispatches without that technician', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'priced-request', emergencyRequest({
      status: 'pending_price_confirmation',
      pricingQuoteId: 'quote-1',
      pendingPriceTechnicianId: 'tech-1',
      pendingPricingSnapshot: { totalPaisa: 145000 },
      pendingPricingQuoteRangePaisa: {
        minimumPaisa: 5000,
        maximumPaisa: 10000,
      },
    }));
    db.put('pricing_quotes', 'quote-1', {
      customerId: 'customer-1',
      category: 'Burst Pipe / Flooding',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      status: 'available',
      currency: 'NPR',
      minimumPaisa: 5000,
      maximumPaisa: 10000,
      expiresAt: new Date(Date.now() + 60 * 60 * 1000),
    });
    db.put('technicians', 'tech-1', technician());

    await withServer(createTestApp(db), async (baseUrl) => {
      const declined = await post(
        baseUrl,
        '/api/emergency/price-confirmation',
        { requestId: 'priced-request', decision: 'decline' },
      );
      assert.equal(declined.response.status, 200);
      assert.deepEqual(declined.body, {
        status: 'declined',
        dispatchStatus: 'no_eligible_technician',
      });
      const request = db.getValue('emergency_requests', 'priced-request');
      assert.equal(request.status, 'pending');
      assert.deepEqual(request.declinedTechnicianIds, ['tech-1']);
      assert.equal(request.pendingPricingSnapshot, null);
      assert.equal(request.assignedTechnicianId, null);
    });
  });

  it('updates status only for the assigned technician', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'assigned',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
      isAvailable: false,
    }));
    db.put('technicians', 'tech-2', technician({
      uid: 'tech-2',
      activeEmergencyRequestId: null,
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/emergency/status',
        { requestId: 'request-1', status: 'accepted' },
        'other-technician-token',
      );
      assert.equal(denied.response.status, 403);

      const accepted = await post(
        baseUrl,
        '/api/emergency/status',
        { requestId: 'request-1', status: 'accepted', uid: 'customer-1' },
        'technician-token',
      );
      assert.equal(accepted.response.status, 200);
      assert.deepEqual(accepted.body, { status: 'accepted' });
    });
  });

  it('restores a missing active lock when the assigned technician accepts', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'assigned',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: null,
      isAvailable: false,
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/status',
        { requestId: 'request-1', status: 'accepted' },
        'technician-token',
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body, { status: 'accepted' });
      assert.equal(db.getValue('emergency_requests', 'request-1').status, 'accepted');
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        'request-1',
      );
    });
  });

  it('does not replace a different active emergency lock during acceptance', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'assigned',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-2',
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/status',
        { requestId: 'request-1', status: 'accepted' },
        'technician-token',
      );
      assert.equal(response.status, 403);
      assert.equal(body.error.code, 'permission-denied');
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        'request-2',
      );
      assert.equal(db.getValue('emergency_requests', 'request-1').status, 'assigned');
    });
  });

  it('clears the active lock after completion without changing availability', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'arrived',
      assignedTechnicianId: 'tech-1',
      estimatedCostNpr: 900,
    }));
    db.put('additional_charge_requests', 'charge-1', {
      emergencyRequestId: 'request-1',
      status: 'approved',
      totalAmount: 250,
    });
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
      isAvailable: true,
    }));
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
      latitude: 27.71,
      longitude: 85.32,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/status',
        { requestId: 'request-1', status: 'completed' },
        'technician-token',
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body, { status: 'completed' });
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        null,
      );
      assert.equal(db.getValue('technicians', 'tech-1').isAvailable, true);
      assert.equal(db.getValue('emergency_requests', 'request-1').status, 'completed');
      assert.equal(
        db.getValue('payments', 'emergency_request-1').grossAmount,
        1150,
      );
      assert.equal(
        db.getValue('payments', 'emergency_request-1').grossAmountPaisa,
        115000,
      );
      assert.equal(
        db.getValue('emergency_requests/request-1/tracking', 'latest'),
        undefined,
      );
    });
  });

  it('declines and redispatches an emergency assignment with the next technician pricing', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'request-decline',
      emergencyRequest({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ activeEmergencyRequestId: 'request-decline' }),
    );
    db.put(
      'technicians',
      'tech-2',
      technician({
        uid: 'tech-2',
        activeEmergencyRequestId: null,
        serviceRates: { plumbing: 1400 },
        calloutFee: 200,
      }),
    );
    db.put('pricing_rules', 'default', {
      enabled: true,
      emergencySurchargePaisa: 50000,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/decline',
        { requestId: 'request-decline' },
        'technician-token',
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body, { status: 'assigned', technicianId: 'tech-2' });
      assert.equal(
        db.getValue('emergency_requests', 'request-decline')
          .assignedTechnicianId,
        'tech-2',
      );
      assert.deepEqual(
        db.getValue('emergency_requests', 'request-decline')
          .declinedTechnicianIds,
        ['tech-1'],
      );
      assert.equal(
        db.getValue('emergency_requests', 'request-decline').estimatedCostNpr,
        2100,
      );
      assert.equal(
        db.getValue('emergency_requests', 'request-decline').estimatedCostPaisa,
        210000,
      );
      assert.equal(
        db.getValue('emergency_requests', 'request-decline')
          .pricingSnapshot.totalPaisa,
        210000,
      );
      assert.equal(
        db.getValue('emergency_requests', 'request-decline').estimatedCostBasis,
        'service_rate',
      );
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        null,
      );
      assert.equal(
        db.getValue('technicians', 'tech-2').activeEmergencyRequestId,
        'request-decline',
      );
      const repeated = await post(
        baseUrl,
        '/api/emergency/decline',
        { requestId: 'request-decline' },
        'technician-token',
      );
      assert.equal(repeated.response.status, 200);
      assert.equal(repeated.body.alreadyDeclined, true);
      assert.equal(repeated.body.status, 'assigned');
      assert.equal(
        db.getValue('emergency_requests', 'request-decline')
          .assignedTechnicianId,
        'tech-2',
      );
    });
  });

  it('records one eligible emergency review and atomically updates the technician aggregate', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'review-1',
      emergencyRequest({
        status: 'completed',
        assignedTechnicianId: 'tech-1',
        isRated: false,
      }),
    );
    db.put('technicians', 'tech-1', technician({
      rating: 4,
      reviewCount: 3,
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const invalid = await post(
        baseUrl,
        '/api/emergency/review',
        { requestId: 'review-1', stars: 6 },
      );
      assert.equal(invalid.response.status, 400);

      const unauthorized = await post(
        baseUrl,
        '/api/emergency/review',
        {
          requestId: 'review-1',
          stars: 5,
          compliments: [],
          reviewText: '',
          tipAmount: 0,
        },
        'other-token',
      );
      assert.equal(unauthorized.response.status, 403);

      const reviewed = await post(
        baseUrl,
        '/api/emergency/review',
        {
          requestId: 'review-1',
          stars: 5,
          compliments: ['Professional'],
          reviewText: 'Arrived promptly.',
          tipAmount: 0,
        },
      );
      assert.equal(reviewed.response.status, 200);
      assert.equal(reviewed.body.reviewCount, 4);
      assert.equal(reviewed.body.rating, 4.25);
      assert.equal(db.getValue('technicians', 'tech-1').rating, 4.25);
      assert.equal(db.getValue('technicians', 'tech-1').reviewCount, 4);
      assert.equal(db.getValue('emergency_requests', 'review-1').isRated, true);
      assert.deepEqual(db.getValue('ratings', 'review-1'), {
        requestId: 'review-1',
        customerId: 'customer-1',
        technicianId: 'tech-1',
        stars: 5,
        compliments: ['Professional'],
        reviewText: 'Arrived promptly.',
        tipAmount: 0,
        moderationStatus: 'pending',
        visibility: 'private',
        createdAt: { serverTimestamp: true },
      });

      const reviewDetails = await post(
        baseUrl,
        '/api/emergency/review/details',
        { requestId: 'review-1' },
      );
      assert.equal(reviewDetails.response.status, 200);
      assert.deepEqual(reviewDetails.body.review, {
        stars: 5,
        compliments: ['Professional'],
        reviewText: 'Arrived promptly.',
        moderationStatus: 'pending',
        createdAt: null,
      });

      const privateReview = await post(
        baseUrl,
        '/api/emergency/review/details',
        { requestId: 'review-1' },
        'other-token',
      );
      assert.equal(privateReview.response.status, 403);

      const retried = await post(
        baseUrl,
        '/api/emergency/review',
        {
          requestId: 'review-1',
          stars: 5,
          compliments: ['Professional'],
          reviewText: 'Arrived promptly.',
          tipAmount: 0,
        },
      );
      assert.equal(retried.response.status, 200);
      assert.equal(retried.body.alreadySubmitted, true);
      const duplicate = await post(
        baseUrl,
        '/api/emergency/review',
        {
          requestId: 'review-1',
          stars: 1,
          compliments: [],
          reviewText: '',
          tipAmount: 0,
        },
      );
      assert.equal(duplicate.response.status, 409);
      assert.equal(db.getValue('technicians', 'tech-1').reviewCount, 4);
    });
  });

  it('allows technicians to view and respond to their own reviews with validation', async () => {
    const db = new MemoryFirestore();
    db.put('ratings', 'review-1', {
      requestId: 'review-1',
      customerId: 'customer-1',
      technicianId: 'tech-1',
      stars: 5,
      compliments: ['Professional'],
      reviewText: 'Great service!',
      moderationStatus: 'approved',
      visibility: 'public',
      createdAt: new Date(),
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const reviewsRes = await post(
        baseUrl,
        '/api/technicians/reviews',
        {},
        'technician-token',
      );
      assert.equal(reviewsRes.response.status, 200);
      assert.equal(reviewsRes.body.reviews.length, 1);
      assert.equal(reviewsRes.body.reviews[0].requestId, 'review-1');

      const forbiddenRespond = await post(
        baseUrl,
        '/api/technicians/respond-review',
        { requestId: 'review-1', responseText: 'Thanks!' },
        'other-technician-token',
      );
      assert.equal(forbiddenRespond.response.status, 403);

      const emptyRespond = await post(
        baseUrl,
        '/api/technicians/respond-review',
        { requestId: 'review-1', responseText: '   ' },
        'technician-token',
      );
      assert.equal(emptyRespond.response.status, 400);

      const validRespond = await post(
        baseUrl,
        '/api/technicians/respond-review',
        { requestId: 'review-1', responseText: 'Thank you for the review!' },
        'technician-token',
      );
      assert.equal(validRespond.response.status, 200);
      assert.equal(
        db.getValue('ratings', 'review-1').technicianResponse,
        'Thank you for the review!',
      );
    });
  });

  it('writes location only for the assigned technician with valid coordinates', async () => {

    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'accepted',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
      isAvailable: false,
    }));
    db.put('technicians', 'tech-2', technician({
      uid: 'tech-2',
      activeEmergencyRequestId: null,
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/emergency/location',
        { requestId: 'request-1', latitude: 27.7, longitude: 85.3 },
        'other-technician-token',
      );
      assert.equal(denied.response.status, 403);

      const written = await post(
        baseUrl,
        '/api/emergency/location',
        { requestId: 'request-1', latitude: 27.71, longitude: 85.32 },
        'technician-token',
      );
      assert.equal(written.response.status, 200);
      assert.deepEqual(written.body, { updated: true });
      const location = db.getValue(
        'emergency_requests/request-1/tracking',
        'latest',
      );
      assert.equal(location.technicianId, 'tech-1');
      assert.equal(location.latitude, 27.71);
      assert.equal(location.longitude, 85.32);
    });
  });

  it('stops location sharing only for the assigned technician', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'accepted',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
      isAvailable: false,
    }));
    db.put('technicians', 'tech-2', technician({
      uid: 'tech-2',
      activeEmergencyRequestId: null,
    }));
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/emergency/location/stop',
        { requestId: 'request-1' },
        'other-technician-token',
      );
      assert.equal(denied.response.status, 403);

      const stopped = await post(
        baseUrl,
        '/api/emergency/location/stop',
        { requestId: 'request-1' },
        'technician-token',
      );
      assert.equal(stopped.response.status, 200);
      assert.deepEqual(stopped.body, { stopped: true });
      assert.equal(
        db.getValue('emergency_requests/request-1/tracking', 'latest'),
        undefined,
      );
    });
  });

  it('removes private technician tracking when an assigned emergency is cancelled', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'accepted',
      assignedTechnicianId: 'tech-1',
    }));
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
      isAvailable: false,
    }));
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
      latitude: 27.71,
      longitude: 85.3,
    });

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/cancel',
        { requestId: 'request-1' },
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body, { status: 'cancelled' });
      assert.equal(
        db.getValue('emergency_requests/request-1/tracking', 'latest'),
        undefined,
      );
      assert.equal(
        db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
        null,
      );
    });
  });

  it('returns approved discovery profiles without private technician fields', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'tech-1', technician());
    db.put('technicians', 'pending', technician({
      uid: 'pending',
      verificationStatus: 'pending',
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/technicians/discover',
        { serviceId: 'plumbing', pageSize: 10 },
      );
      assert.equal(response.status, 200);
      assert.deepEqual(body.technicians.map((profile) => profile.technicianId), [
        'tech-1',
      ]);
      assert.deepEqual(Object.keys(body.technicians[0]).sort(), [
        'completedJobs',
        'experienceYears',
        'isAvailable',
        'name',
        'rating',
        'reviewCount',
        'serviceIds',
        'technicianId',
        'verificationStatus',
        'workType',
      ]);
      assert.equal(body.hasMore, false);
      assert.equal(body.nextCursor, null);
    });
  });

  it('returns real coordinates only for nearby eligible discovery results', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'tech-1', technician());
    db.put('technicians', 'busy', technician({
      uid: 'busy',
      activeEmergencyRequestId: 'active-request',
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/technicians/discover',
        {
          serviceId: 'plumbing',
          latitude: 27.7,
          longitude: 85.3,
          pageSize: 10,
        },
      );
      assert.equal(response.status, 200);
      assert.deepEqual(
        body.technicians.map((profile) => profile.technicianId),
        ['tech-1'],
      );
      assert.equal(body.technicians[0].latitude, 27.71);
      assert.equal(body.technicians[0].longitude, 85.3);
      assert.equal('phone' in body.technicians[0], false);
      assert.equal('email' in body.technicians[0], false);
    });
  });

  it('returns assigned emergency contact data only to the owning customer', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: 'request-1',
    }));
    db.put('emergency_requests', 'request-1', emergencyRequest({
      status: 'accepted',
      assignedTechnicianId: 'tech-1',
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/technicians/assigned-profile',
        { emergencyRequestId: 'request-1', technicianId: 'tech-1' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);

      const authorized = await post(
        baseUrl,
        '/api/technicians/assigned-profile',
        { emergencyRequestId: 'request-1', technicianId: 'tech-1' },
      );
      assert.equal(authorized.response.status, 200);
      assert.deepEqual(authorized.body, {
        technician: {
          technicianId: 'tech-1',
          name: 'Technician One',
          phone: '+977 9810000000',
        },
      });
    });
  });

  it('returns assigned booking profile and phone only to the owning customer', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'tech-1', technician());
    db.put('bookings', 'booking-1', regularBooking({
      status: 'accepted',
      assignedTechnicianId: 'tech-1',
    }));

    await withServer(createTestApp(db), async (baseUrl) => {
      const denied = await post(
        baseUrl,
        '/api/technicians/assigned-profile',
        { bookingId: 'booking-1', technicianId: 'tech-1' },
        'other-token',
      );
      assert.equal(denied.response.status, 403);

      const authorized = await post(
        baseUrl,
        '/api/technicians/assigned-profile',
        { bookingId: 'booking-1', technicianId: 'tech-1' },
      );
      assert.equal(authorized.response.status, 200);
      assert.deepEqual(authorized.body.technician, {
        technicianId: 'tech-1',
        name: 'Technician One',
        workType: 'Independent Contractor',
        verificationStatus: 'approved',
        rating: 4.5,
        reviewCount: 12,
        serviceIds: ['plumbing'],
        isAvailable: true,
        experienceYears: 5,
        completedJobs: 20,
        phone: '+977 9810000000',
      });
    });
  });

  it('starts in production mode on the configured PORT and serves health', async () => {
    const port = await getAvailablePort();
    const keys = [
      'NODE_ENV',
      'PORT',
      'FIREBASE_PROJECT_ID',
      'CORS_ALLOWED_ORIGINS',
    ];
    const originalValues = new Map(
      keys.map((key) => [key, process.env[key]]),
    );
    Object.assign(process.env, {
      NODE_ENV: 'production',
      PORT: String(port),
      FIREBASE_PROJECT_ID: 'fixio-test',
      CORS_ALLOWED_ORIGINS: allowedOrigins.join(','),
    });
    let server;
    try {
      server = await startServer({
        firebaseInitializer: async ({ env }) => {
          assert.equal(env, process.env);
          return {
            auth: {
              verifyIdToken: async () => ({ uid: 'customer-1' }),
            },
            db: new MemoryFirestore(),
          };
        },
      });
      servers.add(server);
      if (!server.listening) await once(server, 'listening');
      assert.equal(server.address().port, port);
      const response = await fetch(`http://127.0.0.1:${port}/health`);
      assert.equal(response.status, 200);
      assert.deepEqual(await response.json(), { status: 'ok' });
    } finally {
      if (server != null) {
        servers.delete(server);
        await new Promise((resolve, reject) => {
          server.close((error) => (error == null ? resolve() : reject(error)));
        });
      }
      for (const [key, value] of originalValues) {
        if (value == null) delete process.env[key];
        else process.env[key] = value;
      }
    }
  });

  it('returns generic errors without exposing internal error details', async () => {
    const db = {
      collection() {
        throw new Error('sensitive database implementation detail');
      },
    };
    await withServer(createTestApp(db), async (baseUrl) => {
      const { response, body } = await post(
        baseUrl,
        '/api/emergency/dispatch',
        { requestId: 'request-1' },
      );
      assert.equal(response.status, 500);
      assert.deepEqual(body, {
        error: {
          code: 'internal',
          message: 'An internal server error occurred.',
        },
      });
      assert.equal(JSON.stringify(body).includes('sensitive'), false);
    });
  });
});

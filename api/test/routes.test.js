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
    db.put('technicians', 'tech-1', technician());
    db.put('technicians', 'tech-2', technician({ uid: 'tech-2' }));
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

  it('offers a future booking to eligible technicians and atomically assigns the first acceptor', async () => {
    const db = new MemoryFirestore();
    db.put(
      'bookings',
      'booking-1',
      regularBooking({ estimatedTotalNpr: 1200 }),
    );
    db.put('technicians', 'tech-1', technician());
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

      const accepted = await post(
        baseUrl,
        '/api/bookings/accept',
        { bookingId: 'booking-1' },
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
        '/api/bookings/complete',
        { bookingId: 'booking-1' },
        'technician-token',
      );
      assert.equal(completed.response.status, 200);
      assert.equal(completed.body.status, 'completed');
      assert.equal(db.getValue('bookings', 'booking-1').status, 'completed');
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmount,
        1500,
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
      assert.equal(repeatedCompletion.body.alreadyCompleted, true);
      assert.equal(
        db.getValue('payments', 'booking_booking-1').grossAmount,
        1500,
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

  it('requires Firebase authentication on all twelve endpoints', async () => {
    const endpoints = [
      ['/api/emergency/dispatch', { requestId: 'request-1' }],
      ['/api/emergency/status', { requestId: 'request-1', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 5 }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/location/stop', { requestId: 'request-1' }],
      ['/api/emergency/cancel', { requestId: 'request-1' }],
      ['/api/bookings/dispatch', { bookingId: 'booking-1' }],
      ['/api/bookings/offers', {}],
      ['/api/bookings/accept', { bookingId: 'booking-1' }],
      ['/api/bookings/complete', { bookingId: 'booking-1' }],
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

  it('rejects invalid and expired Firebase tokens on all twelve endpoints', async () => {
    const endpoints = [
      ['/api/emergency/dispatch', { requestId: 'request-1' }],
      ['/api/emergency/status', { requestId: 'request-1', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 5 }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 27.7,
        longitude: 85.3,
      }],
      ['/api/emergency/location/stop', { requestId: 'request-1' }],
      ['/api/emergency/cancel', { requestId: 'request-1' }],
      ['/api/bookings/dispatch', { bookingId: 'booking-1' }],
      ['/api/bookings/offers', {}],
      ['/api/bookings/accept', { bookingId: 'booking-1' }],
      ['/api/bookings/complete', { bookingId: 'booking-1' }],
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
      ['/api/emergency/dispatch', { requestId: '' }],
      ['/api/emergency/status', { requestId: '', status: 'accepted' }],
      ['/api/emergency/review', { requestId: 'request-1', stars: 6 }],
      ['/api/emergency/location', {
        requestId: 'request-1',
        latitude: 91,
        longitude: 0,
      }],
      ['/api/emergency/location/stop', {}],
      ['/api/emergency/cancel', { requestId: '' }],
      ['/api/bookings/dispatch', { bookingId: '' }],
      ['/api/bookings/accept', { bookingId: '' }],
      ['/api/bookings/complete', { bookingId: '' }],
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
        db.getValue('emergency_requests/request-1/tracking', 'latest'),
        undefined,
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

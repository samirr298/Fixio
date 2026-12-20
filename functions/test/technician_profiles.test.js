import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  TechnicianProfileError,
  discoverTechnicians,
  getAssignedTechnicianProfile,
} from '../src/technician_profiles.js';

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

class MemoryFirestore {
  constructor() {
    this.collections = new Map();
  }

  collection(collectionName) {
    const documents = () => [
      ...(this.collections.get(collectionName) ?? new Map()),
    ].map(([id, value]) => new Snapshot(id, value));

    const query = (
      filters = [],
      cursor = null,
      pageLimit = Number.POSITIVE_INFINITY,
    ) => ({
      doc: (id) => ({
        id,
        get: async () =>
          new Snapshot(id, this.collections.get(collectionName)?.get(id)),
      }),
      where: (field, operator, value) =>
        query([...filters, { field, operator, value }], cursor, pageLimit),
      orderBy: () => query(filters, cursor, pageLimit),
      startAfter: (id) => query(filters, id, pageLimit),
      limit: (count) => query(filters, cursor, count),
      get: async () => {
        let results = documents().filter((document) =>
          filters.every(({ field, operator, value }) => {
            const fieldValue = document.data()?.[field];
            if (operator === '==') return fieldValue === value;
            if (operator === 'array-contains') {
              return Array.isArray(fieldValue) && fieldValue.includes(value);
            }
            throw new Error(`Unsupported query operator: ${operator}`);
          }),
        );
        results.sort((left, right) => left.id.localeCompare(right.id));
        if (cursor != null) {
          results = results.filter((document) => document.id > cursor);
        }
        results = results.slice(0, pageLimit);
        return {
          docs: results,
          size: results.length,
          empty: results.length === 0,
        };
      },
    });

    return {
      ...query(),
    };
  }

  put(collectionName, id, value) {
    if (!this.collections.has(collectionName)) {
      this.collections.set(collectionName, new Map());
    }
    this.collections.get(collectionName).set(id, structuredClone(value));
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
    workingHours: { monday: { enabled: true } },
    activeEmergencyRequestId: 'private-request-id',
    createdAt: 'private-created-at',
    updatedAt: 'private-updated-at',
    ...overrides,
  };
}

function assignedDb({ customerId = 'customer-1', status = 'assigned' } = {}) {
  const db = new MemoryFirestore();
  db.put('technicians', 'tech-1', technician({
    activeEmergencyRequestId: 'emergency-1',
  }));
  db.put('bookings', 'booking-1', {
    customerId,
    assignedTechnicianId: 'tech-1',
  });
  db.put('emergency_requests', 'emergency-1', {
    customerId,
    assignedTechnicianId: 'tech-1',
    status,
  });
  return db;
}

describe('technician discovery callable', () => {
  it('rejects unauthenticated calls', async () => {
    const db = new MemoryFirestore();
    await assert.rejects(
      discoverTechnicians({ db, uid: null }),
      (error) =>
        error instanceof TechnicianProfileError &&
        error.code === 'unauthenticated',
    );
  });

  it('returns only public allowlisted fields when browsing or filtering', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'tech-1', technician());
    db.put(
      'technicians',
      'tech-2',
      technician({ uid: 'tech-2', serviceIds: ['electrical'] }),
    );

    const result = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
    });

    assert.deepEqual(result.technicians.map((profile) => profile.technicianId), [
      'tech-1',
    ]);
    assert.deepEqual(Object.keys(result.technicians[0]).sort(), [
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
    assert.equal(result.technicians[0].name, 'Technician One');
  });

  it('bounds public text and service fields in each response profile', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'large-profile', technician({
      uid: 'large-profile',
      name: 'N'.repeat(5000),
      workType: 'W'.repeat(5000),
      serviceIds: Array(5000).fill('plumbing'),
    }));

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
    });

    assert.equal(page.technicians[0].name, '');
    assert.equal(page.technicians[0].workType, null);
    assert.deepEqual(page.technicians[0].serviceIds, ['plumbing']);
  });

  it('rejects invalid page sizes and cursors', async () => {
    const db = new MemoryFirestore();
    for (const pageSize of [0, 21, 1.5, '20']) {
      await assert.rejects(
        discoverTechnicians({
          db,
          uid: 'customer-1',
          pageSize,
        }),
        (error) => error.code === 'invalid-argument',
      );
    }
    await assert.rejects(
      discoverTechnicians({
        db,
        uid: 'customer-1',
        cursor: 'bad/cursor',
      }),
      (error) => error.code === 'invalid-argument',
    );
    await assert.rejects(
      discoverTechnicians({
        db,
        uid: 'customer-1',
        cursor: ' padded ',
      }),
      (error) => error.code === 'invalid-argument',
    );
    await assert.rejects(
      discoverTechnicians({
        db,
        uid: 'customer-1',
        technicianIds: Array.from({ length: 21 }, (_, index) => `tech-${index}`),
      }),
      (error) => error.code === 'invalid-argument',
    );
  });

  it('returns at most 20 approved profiles and paginates without gaps or duplicates', async () => {
    const db = new MemoryFirestore();
    for (let index = 0; index < 45; index += 1) {
      const id = `tech-${String(index).padStart(3, '0')}`;
      db.put('technicians', id, technician({
        uid: id,
        verificationStatus: 'approved',
      }));
    }

    const profiles = [];
    let cursor = null;
    do {
      const page = await discoverTechnicians({
        db,
        uid: 'customer-1',
        pageSize: 20,
        cursor,
      });
      assert.ok(page.technicians.length <= 20);
      profiles.push(...page.technicians);
      cursor = page.nextCursor;
      assert.equal(page.hasMore, cursor != null);
    } while (cursor != null);

    const ids = profiles.map((profile) => profile.technicianId);
    assert.equal(ids.length, 45);
    assert.equal(new Set(ids).size, 45);
    assert.deepEqual(
      ids,
      Array.from({ length: 45 }, (_, index) =>
        `tech-${String(index).padStart(3, '0')}`,
      ),
    );
  });

  it('advances past a full scan of nonmatching profiles without skipping later matches', async () => {
    const db = new MemoryFirestore();
    for (let index = 0; index < 105; index += 1) {
      const id = `tech-${String(index).padStart(3, '0')}`;
      db.put('technicians', id, technician({
        uid: id,
        serviceIds: index < 100 ? ['electrical'] : ['plumbing'],
      }));
    }

    const emptyPage = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      pageSize: 20,
    });
    assert.deepEqual(emptyPage.technicians, []);
    assert.equal(emptyPage.nextCursor, 'tech-099');
    assert.equal(emptyPage.hasMore, true);

    const matchingPage = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      pageSize: 20,
      cursor: emptyPage.nextCursor,
    });
    assert.deepEqual(
      matchingPage.technicians.map((profile) => profile.technicianId),
      ['tech-100', 'tech-101', 'tech-102', 'tech-103', 'tech-104'],
    );
    assert.equal(matchingPage.nextCursor, null);
    assert.equal(matchingPage.hasMore, false);
  });

  it('reports no further candidates when the 100-document scan cap exhausts the query', async () => {
    const db = new MemoryFirestore();
    for (let index = 0; index < 100; index += 1) {
      const id = `tech-${String(index).padStart(3, '0')}`;
      db.put('technicians', id, technician({
        uid: id,
        serviceIds: ['electrical'],
      }));
    }

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      pageSize: 20,
    });

    assert.deepEqual(page.technicians, []);
    assert.equal(page.nextCursor, null);
    assert.equal(page.hasMore, false);
  });

  it('filters pending, rejected, suspended, and missing-verification profiles', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'approved', technician({
      uid: 'approved',
      verificationStatus: 'approved',
    }));
    for (const status of ['pending', 'rejected', 'suspended', undefined]) {
      const id = status ?? 'missing-status';
      const profile = technician({ uid: id, verificationStatus: status });
      if (status == null) delete profile.verificationStatus;
      db.put('technicians', id, profile);
    }

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
      pageSize: 20,
    });

    assert.deepEqual(
      page.technicians.map((profile) => profile.technicianId),
      ['approved'],
    );
  });

  it('keeps approved unavailable technicians in non-nearby browsing', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'unavailable', technician({
      uid: 'unavailable',
      isAvailable: false,
    }));

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
      pageSize: 20,
    });

    assert.deepEqual(
      page.technicians.map((profile) => profile.technicianId),
      ['unavailable'],
    );
    assert.equal(page.technicians[0].isAvailable, false);
  });

  it('filters by service across pages without returning other skills', async () => {
    const db = new MemoryFirestore();
    for (let index = 0; index < 40; index += 1) {
      const id = `tech-${String(index).padStart(3, '0')}`;
      db.put('technicians', id, technician({
        uid: id,
        serviceIds: index % 2 === 0 ? ['plumbing'] : ['electrical'],
      }));
    }

    const profiles = [];
    let cursor = null;
    do {
      const page = await discoverTechnicians({
        db,
        uid: 'customer-1',
        serviceId: 'plumbing',
        pageSize: 10,
        cursor,
      });
      profiles.push(...page.technicians);
      cursor = page.nextCursor;
    } while (cursor != null);

    assert.equal(profiles.length, 20);
    assert.ok(
      profiles.every((profile) => profile.serviceIds.includes('plumbing')),
    );
    assert.equal(
      new Set(profiles.map((profile) => profile.technicianId)).size,
      20,
    );
  });

  it('excludes ineligible profiles from favourite ID lookups', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'approved', technician({
      uid: 'approved',
      verificationStatus: 'approved',
    }));
    db.put('technicians', 'pending', technician({
      uid: 'pending',
      verificationStatus: 'pending',
    }));

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
      technicianIds: ['approved', 'pending', 'deleted'],
    });

    assert.deepEqual(
      page.technicians.map((profile) => profile.technicianId),
      ['approved'],
    );
    assert.equal(page.hasMore, false);
  });

  it('ranks nearby results by the existing weighted recommendation score', async () => {
    const db = new MemoryFirestore();
    for (const [id, rating, experienceYears, completedJobs] of [
      ['tech-a', 4, 5, 50],
      ['tech-b', 5, 0, 0],
      ['tech-c', 3.5, 10, 100],
    ]) {
      db.put('technicians', id, technician({
        uid: id,
        activeEmergencyRequestId: null,
        latitude: 27.7,
        longitude: 85.3,
        serviceRadiusKm: 5,
        rating,
        experienceYears,
        completedJobs,
      }));
    }

    const page = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      pageSize: 3,
    });

    assert.deepEqual(
      page.technicians.map((profile) => profile.technicianId),
      ['tech-c', 'tech-a', 'tech-b'],
    );
  });

  it('keeps nearby cursors in document order and uses a deterministic page tie-breaker', async () => {
    const db = new MemoryFirestore();
    for (const id of ['tech-a', 'tech-b', 'tech-c', 'tech-d']) {
      db.put('technicians', id, technician({
        uid: id,
        activeEmergencyRequestId: null,
        latitude: 27.7,
        longitude: 85.3,
        serviceRadiusKm: 5,
        rating: id === 'tech-b' ? 5 : 4,
        experienceYears: 2,
        completedJobs: 10,
      }));
    }

    const firstPage = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      pageSize: 2,
    });
    assert.deepEqual(
      firstPage.technicians.map((profile) => profile.technicianId),
      ['tech-b', 'tech-a'],
    );
    assert.equal(firstPage.nextCursor, 'tech-b');
    assert.equal(firstPage.hasMore, true);

    const secondPage = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
      pageSize: 2,
      cursor: firstPage.nextCursor,
    });
    assert.deepEqual(
      secondPage.technicians.map((profile) => profile.technicianId),
      ['tech-c', 'tech-d'],
    );
    assert.equal(secondPage.nextCursor, null);
    assert.equal(secondPage.hasMore, false);
  });

  it('returns server-calculated nearby distance without location or private fields', async () => {
    const db = new MemoryFirestore();
    db.put('technicians', 'near', technician({
      activeEmergencyRequestId: null,
      latitude: 27.7001,
      serviceRadiusKm: 5,
    }));
    db.put('technicians', 'locked', technician({
      uid: 'locked',
      activeEmergencyRequestId: 'request-1',
    }));
    db.put('technicians', 'out-of-range', technician({
      uid: 'out-of-range',
      latitude: 28,
      serviceRadiusKm: 1,
    }));

    const result = await discoverTechnicians({
      db,
      uid: 'customer-1',
      serviceId: 'plumbing',
      latitude: 27.7,
      longitude: 85.3,
    });

    assert.deepEqual(result.technicians.map((profile) => profile.technicianId), [
      'near',
    ]);
    const profile = result.technicians[0];
    assert.ok(profile.distanceKm > 0);
    assert.deepEqual(Object.keys(profile).sort(), [
      'completedJobs',
      'distanceKm',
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
  });

  it('validates service filters and paired nearby coordinates', async () => {
    const db = new MemoryFirestore();
    await assert.rejects(
      discoverTechnicians({
        db,
        uid: 'customer-1',
        serviceId: 'unknown',
      }),
      (error) => error.code === 'invalid-argument',
    );
    await assert.rejects(
      discoverTechnicians({
        db,
        uid: 'customer-1',
        serviceId: 'plumbing',
        latitude: 27.7,
      }),
      (error) => error.code === 'invalid-argument',
    );
  });
});

describe('assigned technician callable', () => {
  it('rejects unauthenticated calls', async () => {
    await assert.rejects(
      getAssignedTechnicianProfile({
        db: new MemoryFirestore(),
        uid: null,
        bookingId: 'booking-1',
        technicianId: 'tech-1',
      }),
      (error) => error.code === 'unauthenticated',
    );
  });

  it('denies access to another customer’s booking or emergency', async () => {
    const db = assignedDb({ customerId: 'customer-2' });
    await assert.rejects(
      getAssignedTechnicianProfile({
        db,
        uid: 'customer-1',
        bookingId: 'booking-1',
        technicianId: 'tech-1',
      }),
      (error) => error.code === 'permission-denied',
    );
    await assert.rejects(
      getAssignedTechnicianProfile({
        db,
        uid: 'customer-1',
        emergencyRequestId: 'emergency-1',
        technicianId: 'tech-1',
      }),
      (error) => error.code === 'permission-denied',
    );
  });

  it('denies a technician ID that differs from the request assignment', async () => {
    const db = assignedDb();
    await assert.rejects(
      getAssignedTechnicianProfile({
        db,
        uid: 'customer-1',
        emergencyRequestId: 'emergency-1',
        technicianId: 'tech-2',
      }),
      (error) => error.code === 'permission-denied',
    );
  });

  it('returns booking history fields but never returns the phone number', async () => {
    const result = await getAssignedTechnicianProfile({
      db: assignedDb(),
      uid: 'customer-1',
      bookingId: 'booking-1',
      technicianId: 'tech-1',
    });

    assert.deepEqual(Object.keys(result.technician).sort(), [
      'name',
      'rating',
      'technicianId',
      'verificationStatus',
      'workType',
    ]);
  });

  it('returns emergency contact phone only to the owning customer', async () => {
    const result = await getAssignedTechnicianProfile({
      db: assignedDb(),
      uid: 'customer-1',
      emergencyRequestId: 'emergency-1',
      technicianId: 'tech-1',
    });

    assert.deepEqual(result.technician, {
      technicianId: 'tech-1',
      name: 'Technician One',
      phone: '+977 9810000000',
    });
  });

  it('omits phone after the emergency becomes terminal', async () => {
    const result = await getAssignedTechnicianProfile({
      db: assignedDb({ status: 'completed' }),
      uid: 'customer-1',
      emergencyRequestId: 'emergency-1',
      technicianId: 'tech-1',
    });

    assert.deepEqual(result.technician, {
      technicianId: 'tech-1',
      name: 'Technician One',
    });
  });

  it('omits emergency contact phone for an unapproved technician', async () => {
    const db = assignedDb();
    db.put('technicians', 'tech-1', technician({
      verificationStatus: 'pending',
      activeEmergencyRequestId: null,
    }));

    const result = await getAssignedTechnicianProfile({
      db,
      uid: 'customer-1',
      emergencyRequestId: 'emergency-1',
      technicianId: 'tech-1',
    });

    assert.deepEqual(result.technician, {
      technicianId: 'tech-1',
      name: 'Technician One',
    });
  });

  it('omits emergency contact phone after the assignment lock is cleared', async () => {
    const db = assignedDb();
    db.put('technicians', 'tech-1', technician({
      activeEmergencyRequestId: null,
    }));

    const result = await getAssignedTechnicianProfile({
      db,
      uid: 'customer-1',
      emergencyRequestId: 'emergency-1',
      technicianId: 'tech-1',
    });

    assert.deepEqual(result.technician, {
      technicianId: 'tech-1',
      name: 'Technician One',
    });
  });
});

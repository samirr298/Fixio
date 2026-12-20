import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  DispatchError,
  cleanupEmergencyLocationOnUpdate,
  dispatchEmergencyRequest,
  distanceKm,
  isValidCoordinate,
  requestEmergencyDispatch,
  serviceIdForEmergencyCategory,
  stopEmergencyTechnicianLocationSharing,
  updateEmergencyTechnicianLocation,
  updateEmergencyJobStatus,
} from '../src/dispatch.js';

const fieldValue = {
  serverTimestamp: () => ({ serverTimestamp: true }),
};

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

  async get() {
    return new Snapshot(
      this.id,
      this.db.getValue(this.collectionName, this.id),
    );
  }

  collection(collectionName) {
    return this.db.collection(
      `${this.collectionName}/${this.id}/${collectionName}`,
    );
  }
}

class MemoryFirestore {
  constructor() {
    this.collections = new Map();
    this.transactionQueue = Promise.resolve();
  }

  collection(collectionName) {
    return {
      doc: (id) => new DocumentReference(this, collectionName, id),
      where: (field, operator, value) => ({
        get: async () => {
          assert.equal(operator, 'array-contains');
          const documents = [...(this.collections.get(collectionName) ?? [])]
            .filter(([, data]) => Array.isArray(data[field]) && data[field].includes(value))
            .map(([id, data]) => new Snapshot(id, data));
          return { docs: documents };
        },
      }),
    };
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

  runTransaction(work) {
    const operation = this.transactionQueue.then(async () => {
      const updates = [];
      const transaction = {
        get: async (reference) =>
          new Snapshot(
            reference.id,
            this.getValue(reference.collectionName, reference.id),
          ),
        update: (reference, data) => updates.push([reference, data]),
        set: (reference, data) => updates.push([reference, data, true]),
        delete: (reference) => updates.push([reference, null, false]),
      };
      const result = await work(transaction);
      for (const [reference, data, shouldSet] of updates) {
        if (data == null) {
          this.deleteValue(reference.collectionName, reference.id);
          continue;
        }
        const collection = this.collections.get(reference.collectionName);
        const current = collection?.get(reference.id);
        if (shouldSet) {
          if (!this.collections.has(reference.collectionName)) {
            this.collections.set(reference.collectionName, new Map());
          }
          this.collections
            .get(reference.collectionName)
            .set(
              reference.id,
              { ...(current ?? {}), ...structuredClone(data) },
            );
        } else {
          if (current == null) throw new Error('Document does not exist.');
          collection.set(reference.id, { ...current, ...structuredClone(data) });
        }
      }
      return result;
    });
    this.transactionQueue = operation.catch(() => {});
    return operation;
  }
}

function request(overrides = {}) {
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

function technician(overrides = {}) {
  return {
    verificationStatus: 'approved',
    isAvailable: true,
    serviceIds: ['plumbing'],
    latitude: 27.71,
    longitude: 85.3,
    serviceRadiusKm: 5,
    ...overrides,
  };
}

describe('emergency dispatch validation', () => {
  it('maps only supported emergency categories and validates coordinates', () => {
    assert.equal(
      serviceIdForEmergencyCategory(' Burst Pipe / Flooding '),
      'plumbing',
    );
    assert.equal(
      serviceIdForEmergencyCategory('Electrical Spark / Blackout'),
      'electrical',
    );
    assert.equal(serviceIdForEmergencyCategory('Gas Leak / Odor'), null);
    assert.equal(serviceIdForEmergencyCategory('Other'), null);
    assert.equal(isValidCoordinate(27.7, 85.3), true);
    assert.equal(isValidCoordinate(91, 85.3), false);
    assert.equal(isValidCoordinate(Number.NaN, 85.3), false);
    assert.ok(distanceKm(27.7, 85.3, 27.7, 85.3) < 0.001);
  });

  it('assigns the nearest approved, available, exact-skill technician in radius', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());
    db.put(
      'technicians',
      'near',
      technician({ latitude: 27.7001, serviceRadiusKm: 1 }),
    );
    db.put(
      'technicians',
      'far',
      technician({ latitude: 27.72, serviceRadiusKm: 5 }),
    );
    db.put(
      'technicians',
      'pending',
      technician({ verificationStatus: 'pending' }),
    );
    db.put('technicians', 'busy', technician({ isAvailable: false }));
    db.put(
      'technicians',
      'locked',
      technician({ activeEmergencyRequestId: 'other-request' }),
    );
    db.put(
      'technicians',
      'outside',
      technician({ latitude: 28, serviceRadiusKm: 1 }),
    );
    db.put(
      'technicians',
      'wrong-service',
      technician({ serviceIds: ['electrical'] }),
    );
    db.put(
      'technicians',
      'invalid-radius',
      technician({ serviceRadiusKm: Number.NaN }),
    );
    db.put(
      'technicians',
      'invalid-coordinate',
      technician({ latitude: 91 }),
    );

    const result = await dispatchEmergencyRequest({
      db,
      fieldValue,
      requestId: 'request-1',
    });

    assert.deepEqual(result, { status: 'assigned', technicianId: 'near' });
    const savedRequest = db.getValue('emergency_requests', 'request-1');
    assert.equal(savedRequest.status, 'assigned');
    assert.equal(savedRequest.assignedTechnicianId, 'near');
    assert.equal(savedRequest.dispatchStatus, 'assigned');
    assert.equal(savedRequest.assignedAt.serverTimestamp, true);
    assert.equal(savedRequest.estimatedEtaMinutes, null);
    assert.equal(savedRequest.estimatedCostNpr, null);
    assert.equal(db.getValue('technicians', 'near').isAvailable, false);
    assert.equal(
      db.getValue('technicians', 'near').activeEmergencyRequestId,
      'request-1',
    );
    assert.equal(db.getValue('technicians', 'far').activeEmergencyRequestId, undefined);
  });

  it('leaves requests unassigned with a clear status when no eligible tech exists', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());
    db.put('technicians', 'unavailable', technician({ isAvailable: false }));

    const result = await dispatchEmergencyRequest({
      db,
      fieldValue,
      requestId: 'request-1',
    });

    assert.deepEqual(result, { status: 'no_eligible_technician' });
    assert.equal(
      db.getValue('emergency_requests', 'request-1').assignedTechnicianId,
      null,
    );
    assert.equal(
      db.getValue('emergency_requests', 'request-1').dispatchStatus,
      'no_eligible_technician',
    );
  });

  it('does not reassign unsupported categories or invalid coordinates', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'unsupported',
      request({ category: 'Gas Leak / Odor' }),
    );
    db.put(
      'emergency_requests',
      'invalid',
      request({ latitude: 91 }),
    );
    db.put(
      'emergency_requests',
      'empty-customer',
      request({ customerId: '' }),
    );
    db.put(
      'emergency_requests',
      'whitespace-customer',
      request({ customerId: '  ' }),
    );

    assert.deepEqual(
      await dispatchEmergencyRequest({
        db,
        fieldValue,
        requestId: 'unsupported',
      }),
      { status: 'unsupported_category' },
    );
    assert.deepEqual(
      await dispatchEmergencyRequest({
        db,
        fieldValue,
        requestId: 'invalid',
      }),
      { status: 'invalid_request' },
    );
    assert.deepEqual(
      await dispatchEmergencyRequest({
        db,
        fieldValue,
        requestId: 'whitespace-customer',
      }),
      { status: 'invalid_request' },
    );
    assert.deepEqual(
      await dispatchEmergencyRequest({
        db,
        fieldValue,
        requestId: 'empty-customer',
      }),
      { status: 'invalid_request' },
    );
    assert.equal(db.getValue('emergency_requests', 'unsupported').assignedTechnicianId, null);
    assert.equal(db.getValue('emergency_requests', 'invalid').assignedTechnicianId, null);
    assert.equal(
      db.getValue('emergency_requests', 'empty-customer').assignedTechnicianId,
      null,
    );
    assert.equal(
      db.getValue('emergency_requests', 'whitespace-customer')
        .assignedTechnicianId,
      null,
    );
  });

  it('allows only the request owner to retry dispatch', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());

    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: 'customer-2',
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError &&
        error.code === 'permission-denied',
    );
    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: null,
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'unauthenticated',
    );
    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: '',
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'unauthenticated',
    );
    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: '   ',
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'unauthenticated',
    );
    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: 'customer-1',
        requestId: '',
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'invalid-argument',
    );
  });

  it('safely retries a failed dispatch and does not assign an already assigned request again', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());
    db.put('technicians', 'later-available', technician({ isAvailable: false }));

    assert.deepEqual(
      await requestEmergencyDispatch({
        db,
        fieldValue,
        uid: 'customer-1',
        requestId: 'request-1',
      }),
      { status: 'no_eligible_technician' },
    );

    db.put('technicians', 'later-available', technician());
    assert.deepEqual(
      await requestEmergencyDispatch({
        db,
        fieldValue,
        uid: 'customer-1',
        requestId: 'request-1',
      }),
      { status: 'assigned', technicianId: 'later-available' },
    );

    await assert.rejects(
      requestEmergencyDispatch({
        db,
        fieldValue,
        uid: 'customer-1',
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError &&
        error.code === 'failed-precondition',
    );
    assert.equal(
      db.getValue('technicians', 'later-available').activeEmergencyRequestId,
      'request-1',
    );
  });

  it('uses the request transaction to prevent duplicate concurrent assignment', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());
    db.put('technicians', 'near', technician());
    db.put(
      'technicians',
      'second',
      technician({ latitude: 27.7002, serviceRadiusKm: 1 }),
    );

    await Promise.all([
      dispatchEmergencyRequest({ db, fieldValue, requestId: 'request-1' }),
      dispatchEmergencyRequest({ db, fieldValue, requestId: 'request-1' }),
    ]);

    const assignedTechnicians = ['near', 'second'].filter(
      (id) =>
        db.getValue('technicians', id).activeEmergencyRequestId === 'request-1',
    );
    assert.equal(assignedTechnicians.length, 1);
    assert.ok(
      ['near', 'second'].includes(
        db.getValue('emergency_requests', 'request-1').assignedTechnicianId,
      ),
    );
  });

  it('does not assign one technician to two concurrent emergency requests', async () => {
    const db = new MemoryFirestore();
    db.put('emergency_requests', 'request-1', request());
    db.put('emergency_requests', 'request-2', request());
    db.put('technicians', 'only-tech', technician());

    await Promise.all([
      dispatchEmergencyRequest({ db, fieldValue, requestId: 'request-1' }),
      dispatchEmergencyRequest({ db, fieldValue, requestId: 'request-2' }),
    ]);

    const requests = ['request-1', 'request-2'].map((id) =>
      db.getValue('emergency_requests', id),
    );
    const assigned = requests.filter(
      (emergency) => emergency.assignedTechnicianId === 'only-tech',
    );
    assert.equal(assigned.length, 1);
    const assignedRequestId = ['request-1', 'request-2'].find(
      (id) =>
        db.getValue('emergency_requests', id).assignedTechnicianId ===
        'only-tech',
    );
    assert.equal(
      db.getValue('technicians', 'only-tech').activeEmergencyRequestId,
      assignedRequestId,
    );
    assert.equal(
      requests.find((emergency) => emergency.assignedTechnicianId == null)
        ?.dispatchStatus,
      'no_eligible_technician',
    );
  });
});

describe('trusted emergency status updates', () => {
  it('rejects unauthorized updates and releases the active lock on completion', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'request-1',
      request({
        status: 'assigned',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ activeEmergencyRequestId: 'request-1', isAvailable: false }),
    );
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
      latitude: 27.7,
      longitude: 85.3,
    });
    db.put(
      'technicians',
      'other',
      technician({ activeEmergencyRequestId: null }),
    );

    await assert.rejects(
      updateEmergencyJobStatus({
        db,
        fieldValue,
        uid: 'other',
        requestId: 'request-1',
        status: 'accepted',
      }),
      (error) =>
        error instanceof DispatchError &&
        error.code === 'permission-denied',
    );
    await assert.rejects(
      updateEmergencyJobStatus({
        db,
        fieldValue,
        uid: 'tech-1',
        requestId: 'request-1',
        status: 'completed',
      }),
      (error) =>
        error instanceof DispatchError &&
        error.code === 'failed-precondition',
    );

    for (const status of ['accepted', 'en_route', 'arrived', 'completed']) {
      await updateEmergencyJobStatus({
        db,
        fieldValue,
        uid: 'tech-1',
        requestId: 'request-1',
        status,
      });
    }

    assert.equal(db.getValue('emergency_requests', 'request-1').status, 'completed');
    assert.equal(
      db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
      null,
    );
    assert.equal(db.getValue('technicians', 'tech-1').isAvailable, false);
    assert.equal(
      db.getValue('emergency_requests/request-1/tracking', 'latest'),
      undefined,
    );
  });
});

describe('trusted emergency technician location', () => {
  function seedActiveJob(db, overrides = {}) {
    db.put(
      'emergency_requests',
      'request-1',
      request({
        status: 'accepted',
        assignedTechnicianId: 'tech-1',
        ...overrides,
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({
        activeEmergencyRequestId: 'request-1',
        isAvailable: false,
      }),
    );
  }

  it('stores only valid live coordinates for the assigned approved technician', async () => {
    const db = new MemoryFirestore();
    seedActiveJob(db);

    assert.deepEqual(
      await updateEmergencyTechnicianLocation({
        db,
        fieldValue,
        uid: 'tech-1',
        requestId: 'request-1',
        latitude: 27.7172,
        longitude: 85.324,
      }),
      { updated: true },
    );
    const location = db.getValue(
      'emergency_requests/request-1/tracking',
      'latest',
    );
    assert.equal(location.requestId, 'request-1');
    assert.equal(location.technicianId, 'tech-1');
    assert.equal(location.latitude, 27.7172);
    assert.equal(location.longitude, 85.324);
    assert.equal(location.updatedAt.serverTimestamp, true);
    assert.ok(location.expiresAt instanceof Date);
    assert.ok(location.expiresAt.getTime() > Date.now());
  });

  it('rejects unauthorized technicians, invalid coordinates, and pre-acceptance sharing', async () => {
    const db = new MemoryFirestore();
    seedActiveJob(db);
    db.put(
      'technicians',
      'other',
      technician({ activeEmergencyRequestId: 'request-1' }),
    );

    const validInput = {
      db,
      fieldValue,
      requestId: 'request-1',
      latitude: 27.7,
      longitude: 85.3,
    };
    await assert.rejects(
      updateEmergencyTechnicianLocation({ ...validInput, uid: 'other' }),
      (error) =>
        error instanceof DispatchError && error.code === 'permission-denied',
    );
    await assert.rejects(
      updateEmergencyTechnicianLocation({
        ...validInput,
        uid: 'tech-1',
        latitude: Number.NaN,
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'invalid-argument',
    );

    db.put('emergency_requests', 'request-1', request({
      status: 'assigned',
      assignedTechnicianId: 'tech-1',
    }));
    await assert.rejects(
      updateEmergencyTechnicianLocation({ ...validInput, uid: 'tech-1' }),
      (error) =>
        error instanceof DispatchError &&
        error.code === 'failed-precondition',
    );
    assert.equal(
      db.getValue('emergency_requests/request-1/tracking', 'latest'),
      undefined,
    );
  });

  it('allows the assigned technician to stop sharing and rejects other users', async () => {
    const db = new MemoryFirestore();
    seedActiveJob(db);
    db.put('technicians', 'other', technician());
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
    });

    await assert.rejects(
      stopEmergencyTechnicianLocationSharing({
        db,
        uid: 'other',
        requestId: 'request-1',
      }),
      (error) =>
        error instanceof DispatchError && error.code === 'permission-denied',
    );
    assert.deepEqual(
      await stopEmergencyTechnicianLocationSharing({
        db,
        uid: 'tech-1',
        requestId: 'request-1',
      }),
      { stopped: true },
    );
    assert.equal(
      db.getValue('emergency_requests/request-1/tracking', 'latest'),
      undefined,
    );
  });

  it('cleans location and the technician lock after cancellation', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'request-1',
      request({
        status: 'cancelled',
        assignedTechnicianId: 'tech-1',
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ activeEmergencyRequestId: 'request-1' }),
    );
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
    });

    assert.equal(
      await cleanupEmergencyLocationOnUpdate({
        db,
        fieldValue,
        requestId: 'request-1',
        previousTechnicianId: 'tech-1',
      }),
      true,
    );
    assert.equal(
      db.getValue('emergency_requests/request-1/tracking', 'latest'),
      undefined,
    );
    assert.equal(
      db.getValue('technicians', 'tech-1').activeEmergencyRequestId,
      null,
    );
  });

  it('cleans the prior location and lock if the assignment changes', async () => {
    const db = new MemoryFirestore();
    db.put(
      'emergency_requests',
      'request-1',
      request({
        status: 'assigned',
        assignedTechnicianId: 'tech-2',
      }),
    );
    db.put(
      'technicians',
      'tech-1',
      technician({ activeEmergencyRequestId: 'request-1' }),
    );
    db.put('emergency_requests/request-1/tracking', 'latest', {
      requestId: 'request-1',
      technicianId: 'tech-1',
    });

    await cleanupEmergencyLocationOnUpdate({
      db,
      fieldValue,
      requestId: 'request-1',
      previousTechnicianId: 'tech-1',
    });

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

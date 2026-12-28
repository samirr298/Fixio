import assert from 'node:assert/strict';
import test from 'node:test';

import {
  respondToLabourQuotation,
  submitLabourQuotation,
} from '../src/services/labour_quotation_service.js';
import { startRegularBooking } from '../src/services/booking_dispatch_service.js';

function createDb(booking, technician = { verificationStatus: 'approved' }) {
  const updates = [];
  const db = {
    collection(name) {
      return {
        doc(id) {
          return { name, id };
        },
      };
    },
    async runTransaction(callback) {
      return callback({
        async get(reference) {
          const value =
            reference.name === 'bookings'
              ? booking
              : reference.name === 'technicians'
                ? technician
                : null;
          return {
            exists: value != null,
            data: () => value,
          };
        },
        update(reference, data) {
          updates.push({ reference, data });
          Object.assign(booking, data);
        },
      });
    },
  };
  return { db, updates };
}

const fieldValue = { serverTimestamp: () => 'server-time' };

test('only assigned approved technician may submit an Other quotation', async () => {
  const booking = {
    assignedTechnicianId: 'tech-1',
    status: 'accepted',
    problemId: 'plumbing_other',
    pricingStatus: 'pendingInspection',
  };
  const { db } = createDb(booking);

  await assert.rejects(
    submitLabourQuotation({
      db,
      fieldValue,
      uid: 'other-tech',
      bookingId: 'booking-1',
      pricePaisa: 120000,
    }),
    { code: 'permission-denied' },
  );
  const result = await submitLabourQuotation({
    db,
    fieldValue,
    uid: 'tech-1',
    bookingId: 'booking-1',
    pricePaisa: 120000,
  });

  assert.equal(result.status, 'quotationPendingApproval');
  assert.equal(booking.quotedLabourPricePaisa, 120000);
});

test('only the booking owner can approve once and confirmed labour is recorded', async () => {
  const booking = {
    customerId: 'customer-1',
    pricingStatus: 'quotationPendingApproval',
    quotedLabourPricePaisa: 125050,
  };
  const { db, updates } = createDb(booking);

  await assert.rejects(
    respondToLabourQuotation({
      db,
      fieldValue,
      uid: 'other-customer',
      bookingId: 'booking-1',
      decision: 'approve',
    }),
    { code: 'permission-denied' },
  );
  const response = await respondToLabourQuotation({
    db,
    fieldValue,
    uid: 'customer-1',
    bookingId: 'booking-1',
    decision: 'approve',
  });

  test('repair cannot start while an Other quotation awaits customer approval', async () => {
    const booking = {
      assignedTechnicianId: 'tech-1',
      status: 'accepted',
      problemId: 'plumbing_other',
      pricingStatus: 'quotationPendingApproval',
    };
    const { db, updates } = createDb(booking);

    await assert.rejects(
      startRegularBooking({
        db,
        fieldValue,
        uid: 'tech-1',
        bookingId: 'booking-1',
      }),
      { code: 'failed-precondition' },
    );
    assert.equal(updates.length, 0);
  });

  test('rejected labour quotation does not set a confirmed labour price', async () => {
    const booking = {
      customerId: 'customer-1',
      pricingStatus: 'quotationPendingApproval',
      quotedLabourPricePaisa: 95000,
    };
    const { db } = createDb(booking);

    const response = await respondToLabourQuotation({
      db,
      fieldValue,
      uid: 'customer-1',
      bookingId: 'booking-1',
      decision: 'reject',
    });

    assert.equal(response.status, 'rejected');
    assert.equal(booking.pricingStatus, 'rejected');
    assert.equal(booking.confirmedLabourPrice, undefined);
  });

  assert.equal(response.status, 'confirmed');
  assert.equal(booking.confirmedLabourPrice, 1250.5);
  assert.equal(booking.confirmedLabourPricePaisa, 125050);
  assert.equal(updates.length, 1);
  await assert.rejects(
    respondToLabourQuotation({
      db,
      fieldValue,
      uid: 'customer-1',
      bookingId: 'booking-1',
      decision: 'approve',
    }),
    { code: 'failed-precondition' },
  );
});

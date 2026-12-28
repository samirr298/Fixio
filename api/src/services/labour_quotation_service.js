const MAX_QUOTATION_PAISA = 5_000_000;
const QUOTABLE_BOOKING_STATUSES = new Set([
  'assigned',
  'accepted',
]);

export class LabourQuotationError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'LabourQuotationError';
    this.code = code;
  }
}

function validBookingId(value) {
  return (
    typeof value === 'string' &&
    value.trim().length > 0 &&
    value === value.trim() &&
    value.length <= 128 &&
    !value.includes('/')
  );
}

function requireUid(uid) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new LabourQuotationError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
}

export async function submitLabourQuotation({
  db,
  fieldValue,
  uid,
  bookingId,
  pricePaisa,
}) {
  requireUid(uid);
  if (
    !validBookingId(bookingId) ||
    !Number.isSafeInteger(pricePaisa) ||
    pricePaisa <= 0 ||
    pricePaisa > MAX_QUOTATION_PAISA
  ) {
    throw new LabourQuotationError(
      'invalid-argument',
      'A valid booking and labour quotation are required.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(bookingRef);
    if (!snapshot.exists || snapshot.data() == null) {
      throw new LabourQuotationError('not-found', 'The booking was not found.');
    }
    const booking = snapshot.data();
    if (booking.assignedTechnicianId !== uid) {
      throw new LabourQuotationError(
        'permission-denied',
        'Only the assigned technician may submit a labour quotation.',
      );
    }
    if (
      !String(booking.problemId ?? '').endsWith('_other') ||
      !QUOTABLE_BOOKING_STATUSES.has(booking.status) ||
      !['pendingInspection', 'rejected'].includes(booking.pricingStatus)
    ) {
      throw new LabourQuotationError(
        'failed-precondition',
        'This booking is not awaiting an inspection quotation.',
      );
    }

    const technicianRef = db.collection('technicians').doc(uid);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (
      !technicianSnapshot.exists ||
      (technicianSnapshot.data()?.verificationStatus !== 'approved' &&
        technicianSnapshot.data()?.isVerified !== true)
    ) {
      throw new LabourQuotationError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }
    transaction.update(bookingRef, {
      quotedLabourPrice: pricePaisa / 100,
      quotedLabourPricePaisa: pricePaisa,
      pricingStatus: 'quotationPendingApproval',
      quotationSubmittedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { status: 'quotationPendingApproval', bookingId };
  });
}

export async function respondToLabourQuotation({
  db,
  fieldValue,
  uid,
  bookingId,
  decision,
}) {
  requireUid(uid);
  if (
    !validBookingId(bookingId) ||
    !['approve', 'reject'].includes(decision)
  ) {
    throw new LabourQuotationError(
      'invalid-argument',
      'A valid booking and quotation decision are required.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  return db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(bookingRef);
    if (!snapshot.exists || snapshot.data() == null) {
      throw new LabourQuotationError('not-found', 'The booking was not found.');
    }
    const booking = snapshot.data();
    if (booking.customerId !== uid) {
      throw new LabourQuotationError(
        'permission-denied',
        'Only the booking owner may respond to a labour quotation.',
      );
    }
    if (
      booking.pricingStatus !== 'quotationPendingApproval' ||
      !Number.isSafeInteger(booking.quotedLabourPricePaisa) ||
      booking.quotedLabourPricePaisa <= 0 ||
      booking.quotedLabourPricePaisa > MAX_QUOTATION_PAISA
    ) {
      throw new LabourQuotationError(
        'failed-precondition',
        'There is no valid pending labour quotation to decide.',
      );
    }

    const approved = decision === 'approve';
    transaction.update(bookingRef, {
      pricingStatus: approved ? 'confirmed' : 'rejected',
      ...(approved
        ? {
            confirmedLabourPrice: booking.quotedLabourPricePaisa / 100,
            confirmedLabourPricePaisa: booking.quotedLabourPricePaisa,
          }
        : {}),
      quotationRespondedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { status: approved ? 'confirmed' : 'rejected', bookingId };
  });
}

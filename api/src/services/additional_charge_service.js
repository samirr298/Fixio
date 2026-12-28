import { sendUserNotification } from './notification_service.js';

const ACTIVE_JOB_STATUSES = new Set([
  'assigned',
  'accepted',
  'confirmed',
  'en_route',
  'arrived',
  'in_progress',
]);
const MAX_CHARGE_PAISA = 5_000_000;

export class AdditionalChargeError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'AdditionalChargeError';
    this.code = code;
  }
}

function validId(value) {
  return (
    typeof value === 'string' &&
    value.trim().length > 0 &&
    value === value.trim() &&
    value.length <= 128 &&
    !value.includes('/')
  );
}

function validPaisa(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

function notifyChargeParticipant({
  db,
  messaging,
  fieldValue,
  recipientUid,
  notificationId,
  title,
  body,
  eventType,
  bookingId,
  emergencyRequestId,
}) {
  return sendUserNotification({
    db,
    messaging,
    fieldValue,
    recipientUid,
    notificationId,
    title,
    body,
    eventType,
    bookingId,
    emergencyRequestId,
  }).catch((error) => {
    console.error('Additional charge notification failed.', {
      notificationId,
      code: error?.code,
    });
  });
}

function baseAmountPaisa(job, jobType) {
  const paisaField =
    jobType === 'emergency' ? 'estimatedCostPaisa' : 'estimatedTotalPaisa';
  const nprField =
    jobType === 'emergency' ? 'estimatedCostNpr' : 'estimatedTotalNpr';
  const paisa =
    jobType === 'booking'
      ? job.confirmedLabourPricePaisa ?? job[paisaField]
      : job[paisaField];
  if (Number.isSafeInteger(paisa) && paisa >= 0) return paisa;
  const npr =
    jobType === 'booking'
      ? job.confirmedLabourPrice ?? job[nprField]
      : job[nprField];
  if (typeof npr !== 'number' || !Number.isFinite(npr) || npr < 0) {
    return null;
  }
  const converted = Math.round(npr * 100);
  return Number.isSafeInteger(converted) ? converted : null;
}

function getJobReference(db, bookingId, emergencyRequestId) {
  const bookingProvided = bookingId != null;
  const emergencyProvided = emergencyRequestId != null;
  const hasBookingId = validId(bookingId);
  const hasEmergencyId = validId(emergencyRequestId);
  if (
    bookingProvided === emergencyProvided ||
    (bookingProvided && !hasBookingId) ||
    (emergencyProvided && !hasEmergencyId)
  ) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'Provide exactly one valid booking ID or emergency request ID.',
    );
  }
  const jobType = hasEmergencyId ? 'emergency' : 'booking';
  const jobId = hasEmergencyId ? emergencyRequestId : bookingId;
  return {
    jobType,
    jobId,
    jobRef: db
      .collection(jobType === 'emergency' ? 'emergency_requests' : 'bookings')
      .doc(jobId),
    chargeReferenceField:
      jobType === 'emergency' ? 'emergencyRequestId' : 'bookingId',
  };
}

function validateChargeInput({
  chargeId,
  description,
  reason,
  category,
  labourCostPaisa,
  materialCostPaisa,
  otherCostPaisa,
  totalAmountPaisa,
}) {
  if (!validId(chargeId)) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'A valid additional charge request ID is required.',
    );
  }
  if (
    typeof description !== 'string' ||
    description.trim().length === 0 ||
    description.trim().length > 1000
  ) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'Describe the additional work in 1 to 1,000 characters.',
    );
  }
  if (
    typeof reason !== 'string' ||
    reason.trim().length === 0 ||
    reason.trim().length > 500
  ) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'Provide a reason in 1 to 500 characters.',
    );
  }
  if (
    typeof category !== 'string' ||
    category.trim().length === 0 ||
    category.trim().length > 80
  ) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'Choose a valid additional-work category.',
    );
  }

  const costs = [labourCostPaisa, materialCostPaisa, otherCostPaisa];
  if (costs.some((amount) => !validPaisa(amount))) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'Additional charge amounts must be non-negative whole paisa values.',
    );
  }
  const calculatedTotal = costs.reduce((sum, amount) => sum + amount, 0);
  if (
    !Number.isSafeInteger(calculatedTotal) ||
    !validPaisa(totalAmountPaisa) ||
    calculatedTotal !== totalAmountPaisa ||
    totalAmountPaisa <= 0 ||
    totalAmountPaisa > MAX_CHARGE_PAISA
  ) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'The proposed total must match its breakdown and not exceed NPR 50,000.',
    );
  }
}

export async function createAdditionalChargeRequest({
  db,
  fieldValue,
  messaging,
  uid,
  chargeId,
  bookingId,
  emergencyRequestId,
  description,
  reason,
  category,
  labourCostPaisa,
  materialCostPaisa,
  otherCostPaisa,
  totalAmountPaisa,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new AdditionalChargeError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  validateChargeInput({
    chargeId,
    description,
    reason,
    category,
    labourCostPaisa,
    materialCostPaisa,
    otherCostPaisa,
    totalAmountPaisa,
  });
  const { jobType, jobId, jobRef, chargeReferenceField } = getJobReference(
    db,
    bookingId,
    emergencyRequestId,
  );
  const chargeRef = db.collection('additional_charge_requests').doc(chargeId);
  const technicianRef = db.collection('technicians').doc(uid);

  const result = await db.runTransaction(async (transaction) => {
    const jobSnapshot = await transaction.get(jobRef);
    const technicianSnapshot = await transaction.get(technicianRef);
    const chargeSnapshot = await transaction.get(chargeRef);
    const pendingCharges = await transaction.get(
      db
        .collection('additional_charge_requests')
        .where(chargeReferenceField, '==', jobId),
    );
    if (!jobSnapshot.exists || jobSnapshot.data() == null) {
      throw new AdditionalChargeError('not-found', 'The job was not found.');
    }
    if (chargeSnapshot.exists) {
      throw new AdditionalChargeError(
        'already-exists',
        'This additional charge request ID is already in use.',
      );
    }
    const job = jobSnapshot.data();
    const technician =
      technicianSnapshot.exists && technicianSnapshot.data() != null
        ? technicianSnapshot.data()
        : null;
    if (
      job.assignedTechnicianId !== uid ||
      typeof job.customerId !== 'string' ||
      job.customerId.trim().length === 0 ||
      technician == null ||
      (technician.verificationStatus !== 'approved' &&
        technician.isVerified !== true)
    ) {
      throw new AdditionalChargeError(
        'permission-denied',
        'Only the assigned approved technician can request a charge.',
      );
    }
    if (!ACTIVE_JOB_STATUSES.has(job.status)) {
      throw new AdditionalChargeError(
        'failed-precondition',
        'Additional charges can only be requested for an active job.',
      );
    }
    if (
      jobType === 'booking' &&
      String(job.problemId ?? '').endsWith('_other') &&
      job.pricingStatus !== 'confirmed'
    ) {
      throw new AdditionalChargeError(
        'failed-precondition',
        'Additional charge requests require an approved labour quotation.',
      );
    }
    if (
      pendingCharges.docs.some((document) => {
        const existing = document.data();
        return (
          String(existing.status ?? '').toLowerCase() === 'pending' &&
          existing[chargeReferenceField] === jobId
        );
      })
    ) {
      throw new AdditionalChargeError(
        'failed-precondition',
        'A pending additional charge request already exists for this job.',
      );
    }

    const serverTime = fieldValue.serverTimestamp();
    transaction.set(chargeRef, {
      id: chargeId,
      bookingId: jobType === 'booking' ? jobId : null,
      emergencyRequestId: jobType === 'emergency' ? jobId : null,
      customerId: job.customerId,
      technicianId: uid,
      technicianName:
        technician.name ?? technician.fullName ?? 'Technician',
      description: description.trim(),
      category: category.trim(),
      reason: reason.trim(),
      labourCostPaisa,
      materialCostPaisa,
      otherCostPaisa,
      totalAmountPaisa,
      originalBookingAmountPaisa: baseAmountPaisa(job, jobType),
      currency: 'NPR',
      status: 'pending',
      createdAt: serverTime,
      updatedAt: serverTime,
    });
    return {
      status: 'pending',
      chargeId,
      customerId: job.customerId,
    };
  });
  await notifyChargeParticipant({
    db,
    messaging,
    fieldValue,
    recipientUid: result.customerId,
    notificationId: `charge-${chargeId}-requested`,
    title: 'Technician requested an additional charge',
    body: `Review the additional work and NPR ${(totalAmountPaisa / 100).toFixed(2)} request before deciding.`,
    eventType: 'additional_charge_requested',
    bookingId: jobType === 'booking' ? jobId : undefined,
    emergencyRequestId: jobType === 'emergency' ? jobId : undefined,
  });
  return { status: result.status, chargeId: result.chargeId };
}

export async function respondToAdditionalCharge({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
  status,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new AdditionalChargeError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  if (!validId(requestId) || !['approved', 'rejected'].includes(status)) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'A valid request ID and approval or rejection decision are required.',
    );
  }

  const chargeRef = db
    .collection('additional_charge_requests')
    .doc(requestId);
  const result = await db.runTransaction(async (transaction) => {
    const chargeSnapshot = await transaction.get(chargeRef);
    if (!chargeSnapshot.exists || chargeSnapshot.data() == null) {
      throw new AdditionalChargeError(
        'not-found',
        'Additional charge request not found.',
      );
    }
    const charge = chargeSnapshot.data();
    if (charge.customerId !== uid) {
      throw new AdditionalChargeError(
        'permission-denied',
        'Only the customer who owns this job can decide this charge.',
      );
    }
    if (String(charge.status ?? '').toLowerCase() !== 'pending') {
      throw new AdditionalChargeError(
        'failed-precondition',
        'This additional charge request is no longer pending.',
      );
    }
    if (status === 'approved') {
      const { jobRef } = getJobReference(
        db,
        charge.bookingId,
        charge.emergencyRequestId,
      );
      const jobSnapshot = await transaction.get(jobRef);
      if (
        !jobSnapshot.exists ||
        !ACTIVE_JOB_STATUSES.has(jobSnapshot.data()?.status)
      ) {
        throw new AdditionalChargeError(
          'failed-precondition',
          'Charges can only be approved while the job is active.',
        );
      }
    }
    const serverTime = fieldValue.serverTimestamp();
    transaction.update(chargeRef, {
      status,
      updatedAt: serverTime,
      respondedAt: serverTime,
      respondedBy: uid,
    });
    return {
      status,
      chargeId: requestId,
      technicianId: charge.technicianId,
      bookingId: charge.bookingId,
      emergencyRequestId: charge.emergencyRequestId,
      totalAmountPaisa: charge.totalAmountPaisa,
    };
  });
  await notifyChargeParticipant({
    db,
    messaging,
    fieldValue,
    recipientUid: result.technicianId,
    notificationId: `charge-${requestId}-${status}`,
    title: `Customer ${status} the additional charge`,
    body: `The customer ${status} your NPR ${(result.totalAmountPaisa / 100).toFixed(2)} request.`,
    eventType: `additional_charge_${status}`,
    bookingId: result.bookingId ?? undefined,
    emergencyRequestId: result.emergencyRequestId ?? undefined,
  });
  return { status: result.status, chargeId: result.chargeId };
}

export async function cancelAdditionalChargeRequest({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new AdditionalChargeError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  if (!validId(requestId)) {
    throw new AdditionalChargeError(
      'invalid-argument',
      'A valid additional charge request ID is required.',
    );
  }

  const chargeRef = db
    .collection('additional_charge_requests')
    .doc(requestId);
  const result = await db.runTransaction(async (transaction) => {
    const chargeSnapshot = await transaction.get(chargeRef);
    if (!chargeSnapshot.exists || chargeSnapshot.data() == null) {
      throw new AdditionalChargeError(
        'not-found',
        'Additional charge request not found.',
      );
    }
    const charge = chargeSnapshot.data();
    if (charge.technicianId !== uid) {
      throw new AdditionalChargeError(
        'permission-denied',
        'Only the requesting technician can cancel this charge.',
      );
    }
    if (String(charge.status ?? '').toLowerCase() !== 'pending') {
      throw new AdditionalChargeError(
        'failed-precondition',
        'Only pending additional charge requests can be cancelled.',
      );
    }
    const serverTime = fieldValue.serverTimestamp();
    transaction.update(chargeRef, {
      status: 'cancelled',
      updatedAt: serverTime,
      respondedAt: serverTime,
      respondedBy: uid,
    });
    return {
      status: 'cancelled',
      chargeId: requestId,
      customerId: charge.customerId,
      bookingId: charge.bookingId,
      emergencyRequestId: charge.emergencyRequestId,
    };
  });
  await notifyChargeParticipant({
    db,
    messaging,
    fieldValue,
    recipientUid: result.customerId,
    notificationId: `charge-${requestId}-cancelled`,
    title: 'Technician cancelled an additional charge',
    body: `The technician cancelled the additional charge request "${requestId}".`,
    eventType: 'additional_charge_cancelled',
    bookingId: result.bookingId ?? undefined,
    emergencyRequestId: result.emergencyRequestId ?? undefined,
  });
  return { status: result.status, chargeId: result.chargeId };
}

import { distanceKm, isValidCoordinate } from './dispatch_service.js';
import { createPendingCompletionPayment } from './completion_payment_service.js';
import { sendUserNotification } from './notification_service.js';

const VALID_SERVICE_IDS = new Set([
  'plumbing',
  'electrical',
  'heating_ac',
  'appliances',
  'carpentry',
  'painting',
]);
const TERMINAL_BOOKING_STATUSES = new Set(['completed', 'cancelled']);
const OFFERABLE_BOOKING_STATUSES = new Set(['pending', 'rescheduled']);
const KATHMANDU_TIME_ZONE = 'Asia/Kathmandu';

export class BookingDispatchError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'BookingDispatchError';
    this.code = code;
  }
}

export async function listBookingOffers({ db, uid }) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const technicianSnapshot = await db.collection('technicians').doc(uid).get();
  const technician = technicianSnapshot.data();
  if (
    !technicianSnapshot.exists ||
    (technician?.verificationStatus !== 'approved' &&
      technician?.isVerified !== true)
  ) {
    throw new BookingDispatchError(
      'permission-denied',
      'Only approved technicians can view booking offers.',
    );
  }

  const offersSnapshot = await db
    .collection('bookings')
    .where('offeredTechnicianIds', 'array-contains', uid)
    .limit(100)
    .get();
  const bookings = offersSnapshot.docs
    .map((document) => {
      const booking = document.data();
      for (const field of ['appointmentDate', 'createdAt']) {
        const value = booking[field];
        if (value != null && typeof value.toDate === 'function') {
          booking[field] = value.toDate().toISOString();
        } else if (value instanceof Date) {
          booking[field] = value.toISOString();
        }
      }
      return { ...booking, id: document.id };
    })
    .filter(
      (booking) =>
        OFFERABLE_BOOKING_STATUSES.has(booking.status) &&
        booking.assignedTechnicianId == null,
    );

  return { bookings };
}

function validDocumentId(id) {
  return (
    typeof id === 'string' &&
    id.trim().length > 0 &&
    id === id.trim() &&
    id.length <= 128 &&
    !id.includes('/')
  );
}

function appointmentDateOf(value) {
  if (value == null) return null;
  if (value != null && typeof value.toDate === 'function') {
    const date = value.toDate();
    return date instanceof Date && Number.isFinite(date.getTime())
      ? date
      : null;
  }
  const date = value instanceof Date ? value : new Date(value);
  return Number.isFinite(date.getTime()) ? date : null;
}

function parseTime(value) {
  if (typeof value !== 'string') return null;
  const match = value.trim().match(/^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$/i);
  if (!match) return null;
  let hour = Number(match[1]);
  const minute = Number(match[2]);
  const meridiem = match[3]?.toUpperCase();
  if (minute > 59 || hour > (meridiem ? 12 : 23)) return null;
  if (meridiem) {
    if (hour < 1) return null;
    hour = (hour % 12) + (meridiem === 'PM' ? 12 : 0);
  }
  return hour * 60 + minute;
}

function bookingDateKey(booking, date = appointmentDateOf(booking.appointmentDate)) {
  if (
    typeof booking.appointmentDateKey === 'string' &&
    /^\d{4}-\d{2}-\d{2}$/.test(booking.appointmentDateKey)
  ) {
    return booking.appointmentDateKey;
  }
  return date == null ? null : slotDateKey(date);
}

function scheduleFor(technician, booking) {
  const dateKey = bookingDateKey(booking);
  if (dateKey == null) return false;
  const dateAtNoon = new Date(`${dateKey}T12:00:00.000Z`);
  const weekday = new Intl.DateTimeFormat('en-US', {
    timeZone: KATHMANDU_TIME_ZONE,
    weekday: 'long',
  })
    .format(dateAtNoon)
    .toLowerCase();
  const day = technician.workingHours?.[weekday];
  if (day?.enabled !== true) return false;
  const appointmentMinutes = parseTime(booking.appointmentTime);
  const startMinutes = parseTime(day.start);
  const endMinutes = parseTime(day.end);
  return (
    appointmentMinutes != null &&
    startMinutes != null &&
    endMinutes != null &&
    appointmentMinutes >= startMinutes &&
    appointmentMinutes < endMinutes
  );
}

function isEligibleTechnician(booking, technician) {
  if (
    (technician.verificationStatus !== 'approved' &&
      technician.isVerified !== true) ||
    technician.isAvailable !== true ||
    !Array.isArray(technician.serviceIds) ||
    !technician.serviceIds.includes(booking.serviceId) ||
    !isValidCoordinate(booking.latitude, booking.longitude) ||
    !isValidCoordinate(technician.latitude, technician.longitude) ||
    typeof technician.serviceRadiusKm !== 'number' ||
    !Number.isFinite(technician.serviceRadiusKm) ||
    technician.serviceRadiusKm <= 0 ||
    !scheduleFor(technician, booking)
  ) {
    return false;
  }
  return (
    distanceKm(
      booking.latitude,
      booking.longitude,
      technician.latitude,
      technician.longitude,
    ) <= technician.serviceRadiusKm
  );
}

function slotDateKey(date) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: KATHMANDU_TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const values = Object.fromEntries(
    parts.filter((part) => part.type !== 'literal').map((part) => [
      part.type,
      part.value,
    ]),
  );
  return `${values.year}-${values.month}-${values.day}`;
}

function slotDocumentId(technicianId, booking, time) {
  const cleanTime = time.replaceAll(/[^a-zA-Z0-9]/g, '_').toLowerCase();
  return `${technicianId}_${bookingDateKey(booking)}_${cleanTime}`;
}

function sameBookingDate(left, right) {
  return bookingDateKey(left) != null &&
    bookingDateKey(left) === bookingDateKey(right);
}

function validateBookingForDispatch(booking) {
  if (!VALID_SERVICE_IDS.has(booking?.serviceId)) {
    throw new BookingDispatchError(
      'invalid-argument',
      'This booking has an unsupported service category.',
    );
  }
  if (
    !isValidCoordinate(booking.latitude, booking.longitude) ||
    typeof booking.appointmentTime !== 'string' ||
    parseTime(booking.appointmentTime) == null ||
    appointmentDateOf(booking.appointmentDate) == null ||
    (booking.appointmentDateKey != null &&
      !/^\d{4}-\d{2}-\d{2}$/.test(booking.appointmentDateKey))
  ) {
    throw new BookingDispatchError(
      'failed-precondition',
      'The booking needs a valid location, date, and appointment time.',
    );
  }
}

async function loadPendingCustomerBooking({ db, uid, bookingId }) {
  if (!validDocumentId(bookingId)) {
    throw new BookingDispatchError(
      'invalid-argument',
      'A valid booking ID is required.',
    );
  }
  const bookingRef = db.collection('bookings').doc(bookingId);
  const snapshot = await bookingRef.get();
  if (!snapshot.exists) {
    throw new BookingDispatchError('not-found', 'The booking was not found.');
  }
  const booking = snapshot.data();
  if (booking.customerId !== uid) {
    throw new BookingDispatchError(
      'permission-denied',
      'You are not authorized to dispatch this booking.',
    );
  }
  if (
    !OFFERABLE_BOOKING_STATUSES.has(booking.status) ||
    booking.assignedTechnicianId != null
  ) {
    return { bookingRef, booking, dispatchable: false };
  }
  validateBookingForDispatch(booking);
  return { bookingRef, booking, dispatchable: true };
}

export async function dispatchRegularBooking({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError('unauthenticated', 'Authentication is required.');
  }
  const loaded = await loadPendingCustomerBooking({ db, uid, bookingId });
  const { bookingRef, booking, dispatchable } = loaded;
  if (!dispatchable) {
    return {
      status: booking.dispatchStatus ?? booking.status ?? 'not_dispatchable',
      offeredCount: Array.isArray(booking.offeredTechnicianIds)
        ? booking.offeredTechnicianIds.length
        : 0,
    };
  }

  const technicianSnapshot = await db
    .collection('technicians')
    .where('serviceIds', 'array-contains', booking.serviceId)
    .get();
  const eligible = technicianSnapshot.docs.filter((document) =>
    isEligibleTechnician(booking, document.data()),
  );
  const existingOffers = new Set(
    Array.isArray(booking.offeredTechnicianIds)
      ? booking.offeredTechnicianIds
      : [],
  );
  const offeredTechnicianIds = [
    ...new Set([
      ...[...existingOffers].filter((id) =>
        eligible.some((document) => document.id === id),
      ),
      ...eligible.map((document) => document.id),
    ]),
  ];
  const newlyOffered = offeredTechnicianIds.filter((id) => !existingOffers.has(id));
  const dispatchStatus =
    offeredTechnicianIds.length > 0 ? 'offered' : 'no_eligible_technician';

  const result = await db.runTransaction(async (transaction) => {
    const currentSnapshot = await transaction.get(bookingRef);
    const current = currentSnapshot.data();
    if (!currentSnapshot.exists || current == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    if (current.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'You are not authorized to dispatch this booking.',
      );
    }
    if (
      !OFFERABLE_BOOKING_STATUSES.has(current.status) ||
      current.assignedTechnicianId != null
    ) {
      return {
        status: current.dispatchStatus ?? current.status ?? 'not_dispatchable',
        offeredCount: current.offeredTechnicianIds?.length ?? 0,
      };
    }
    transaction.update(bookingRef, {
      dispatchStatus,
      offeredTechnicianIds,
      dispatchAttemptedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { status: dispatchStatus, offeredCount: offeredTechnicianIds.length };
  });

  if (result.status === 'offered') {
    const notifications = newlyOffered.map((technicianId) =>
      sendUserNotification({
        db,
        messaging,
        fieldValue,
        recipientUid: technicianId,
        title: 'New service booking',
        body: `${booking.serviceTitle || booking.serviceName} is requested for ${booking.appointmentTime}.`,
        eventType: 'booking_offer',
        bookingId,
      }).catch((error) => {
        console.error('Booking offer notification failed.', {
          bookingId,
          technicianId,
          code: error?.code,
        });
      }),
    );
    await Promise.all(notifications);
  }

  return result;
}

export async function acceptRegularBooking({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError('unauthenticated', 'Authentication is required.');
  }
  if (!validDocumentId(bookingId)) {
    throw new BookingDispatchError(
      'invalid-argument',
      'A valid booking ID is required.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const technicianRef = db.collection('technicians').doc(uid);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.status === 'accepted' && booking.assignedTechnicianId === uid) {
      return {
        status: 'accepted',
        bookingId,
        alreadyAccepted: true,
        customerId: booking.customerId,
        serviceTitle: booking.serviceTitle || booking.serviceName,
      };
    }
    if (
      !OFFERABLE_BOOKING_STATUSES.has(booking.status) ||
      booking.assignedTechnicianId != null
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking is no longer available to accept.',
      );
    }
    if (
      !Array.isArray(booking.offeredTechnicianIds) ||
      !booking.offeredTechnicianIds.includes(uid)
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'This booking was not offered to your technician account.',
      );
    }
    validateBookingForDispatch(booking);

    const technicianSnapshot = await transaction.get(technicianRef);
    if (!technicianSnapshot.exists || technicianSnapshot.data() == null) {
      throw new BookingDispatchError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }
    const technician = technicianSnapshot.data();
    if (!isEligibleTechnician(booking, technician)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'Your approval, service, availability, coverage, or working hours no longer match this booking.',
      );
    }

    const reservationId = slotDocumentId(uid, booking, booking.appointmentTime);
    const reservationRef = db
      .collection('slot_reservations')
      .doc(reservationId);
    const reservationSnapshot = await transaction.get(reservationRef);
    const existingBookings = await transaction.get(
      db.collection('bookings').where('assignedTechnicianId', '==', uid),
    );
    const hasConflictingBooking = existingBookings.docs.some((document) => {
      const current = document.data();
      return (
        document.id !== bookingId &&
        sameBookingDate(current, booking) &&
        current.appointmentTime === booking.appointmentTime &&
        !TERMINAL_BOOKING_STATUSES.has(current.status)
      );
    });
    if (reservationSnapshot.exists || hasConflictingBooking) {
      throw new BookingDispatchError(
        'failed-precondition',
        'Another booking already occupies this appointment time.',
      );
    }

    transaction.set(reservationRef, {
      bookingId,
      technicianId: uid,
      date: bookingDateKey(booking),
      time: booking.appointmentTime,
      reservedAt: fieldValue.serverTimestamp(),
    });
    transaction.update(bookingRef, {
      status: 'accepted',
      assignedTechnicianId: uid,
      offeredTechnicianIds: [],
      dispatchStatus: 'accepted',
      acceptedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'accepted',
      bookingId,
      alreadyAccepted: false,
      customerId: booking.customerId,
      serviceTitle: booking.serviceTitle || booking.serviceName,
    };
  });
  if (!result.alreadyAccepted) {
    await sendUserNotification({
      db,
      messaging,
      fieldValue,
      recipientUid: result.customerId,
      title: 'Technician accepted your booking',
      body: `${result.serviceTitle || 'Your service booking'} has been accepted.`,
      eventType: 'booking_accepted',
      bookingId,
    }).catch((error) => {
      console.error('Booking acceptance notification failed.', {
        bookingId,
        code: error?.code,
      });
    });
  }
  return {
    status: result.status,
    bookingId: result.bookingId,
    alreadyAccepted: result.alreadyAccepted,
  };
}

export async function completeRegularBooking({
  db,
  fieldValue,
  uid,
  bookingId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError('unauthenticated', 'Authentication is required.');
  }
  if (!validDocumentId(bookingId)) {
    throw new BookingDispatchError(
      'invalid-argument',
      'A valid booking ID is required.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const technicianRef = db.collection('technicians').doc(uid);
  const paymentRef = db.collection('payments').doc(`booking_${bookingId}`);
  return db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.status === 'completed' && booking.assignedTechnicianId === uid) {
      await createPendingCompletionPayment({
        db,
        fieldValue,
        transaction,
        paymentRef,
        jobId: bookingId,
        jobType: 'booking',
        technicianId: uid,
        serviceTitle: booking.serviceTitle || booking.serviceName || 'Service booking',
        baseAmount: booking.estimatedTotalNpr,
      });
      return { status: 'completed', bookingId, alreadyCompleted: true };
    }
    if (
      booking.assignedTechnicianId !== uid ||
      booking.status !== 'accepted'
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the assigned technician can complete this active booking.',
      );
    }
    const technicianSnapshot = await transaction.get(technicianRef);
    if (
      !technicianSnapshot.exists ||
      (technicianSnapshot.data()?.verificationStatus !== 'approved' &&
        technicianSnapshot.data()?.isVerified !== true)
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }

    const reservations = await transaction.get(
      db.collection('slot_reservations').where('bookingId', '==', bookingId),
    );
    await createPendingCompletionPayment({
      db,
      fieldValue,
      transaction,
      paymentRef,
      jobId: bookingId,
      jobType: 'booking',
      technicianId: uid,
      serviceTitle: booking.serviceTitle || booking.serviceName || 'Service booking',
      baseAmount: booking.estimatedTotalNpr,
    });
    for (const reservation of reservations.docs) {
      if (reservation.data().technicianId !== uid) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The booking slot reservation belongs to another technician.',
        );
      }
      transaction.delete(
        db.collection('slot_reservations').doc(reservation.id),
      );
    }
    transaction.update(bookingRef, {
      status: 'completed',
      completedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { status: 'completed', bookingId, alreadyCompleted: false };
  });
}

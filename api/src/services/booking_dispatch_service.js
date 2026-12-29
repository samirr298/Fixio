import { randomUUID } from 'node:crypto';

import { distanceKm, isValidCoordinate } from './dispatch_service.js';
import { createPendingCompletionPayment } from './completion_payment_service.js';
import { sendUserNotification } from './notification_service.js';
import {
  activePricingRules,
  bookingPricingSnapshot,
  estimateBookingPrice,
  loadActivePricingRules,
} from './pricing_service.js';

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
const CUSTOMER_MANAGEABLE_BOOKING_STATUSES = new Set([
  'pending',
  'assigned',
  'accepted',
  'confirmed',
  'rescheduled',
]);
const PENDING_CONFLICT_STATUSES = new Set([
  'pending_review',
  'pending_customer_response',
]);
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
  const pricingRules = await loadActivePricingRules(db);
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
      delete booking.preferredTechnicianId;
      delete booking.preferredTechnicianStatus;
      delete booking.preferredTechnicianFallbackReleased;
      const needsInspection = needsInspectionQuotation(booking);
      const pricingSnapshot = needsInspection ? null : bookingPricingSnapshot({
        booking,
        technician,
        rules: pricingRules,
        distanceKm: distanceKm(
          booking.latitude,
          booking.longitude,
          technician.latitude,
          technician.longitude,
        ),
      });
      const estimate = needsInspection
        ? { amount: null, basis: null }
        : pricingSnapshot == null
          ? estimateBookingPrice(booking, technician, pricingRules)
          : {
            amount: pricingSnapshot.totalNpr,
            basis: pricingSnapshot.basis,
          };
      return {
        ...booking,
        id: document.id,
        estimatedTotalNpr: needsInspection
          ? null
          : pricingSnapshot?.totalNpr ?? estimate.amount,
        estimatedTotalPaisa: needsInspection
          ? null
          : pricingSnapshot?.totalPaisa ?? booking.estimatedTotalPaisa ?? null,
        estimatedCostBasis: estimate.basis,
        pricingSnapshot: needsInspection
          ? null
          : pricingSnapshot ?? booking.pricingSnapshot ?? null,
      };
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

function needsInspectionQuotation(booking) {
  return String(booking.problemId ?? '').endsWith('_other');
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
    (technician.activeEmergencyRequestId != null &&
      technician.activeEmergencyRequestId !== '') ||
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

function hasAvailableSlot(technicianId, booking, reservations, bookings) {
  return (
    !reservations.some(
      (reservation) =>
        reservation.technicianId === technicianId &&
        reservation.time === booking.appointmentTime,
    ) &&
    !bookings.some(
      (existing) =>
        existing.assignedTechnicianId === technicianId &&
        existing.appointmentTime === booking.appointmentTime &&
        !TERMINAL_BOOKING_STATUSES.has(existing.status),
    )
  );
}

export async function getBookingAvailability({
  db,
  uid,
  serviceId,
  latitude,
  longitude,
  appointmentDateKey,
  appointmentTimes,
  preferredTechnicianId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  const date = new Date(`${appointmentDateKey}T00:00:00.000Z`);
  if (
    !VALID_SERVICE_IDS.has(serviceId) ||
    !isValidCoordinate(latitude, longitude) ||
    typeof appointmentDateKey !== 'string' ||
    !/^\d{4}-\d{2}-\d{2}$/.test(appointmentDateKey) ||
    !Number.isFinite(date.getTime()) ||
    slotDateKey(date) !== appointmentDateKey ||
    appointmentDateKey < slotDateKey(new Date()) ||
    !Array.isArray(appointmentTimes) ||
    appointmentTimes.length === 0 ||
    appointmentTimes.length > 20 ||
    appointmentTimes.some(
      (time) => typeof time !== 'string' || parseTime(time) == null,
    ) ||
    (preferredTechnicianId != null && !validDocumentId(preferredTechnicianId))
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'A valid service, location, appointment date, and time list are required.',
    );
  }

  if (preferredTechnicianId != null) {
    const favourite = await db
      .collection('users')
      .doc(uid)
      .collection('favourites')
      .doc(preferredTechnicianId)
      .get();
    if (!favourite.exists) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This technician is no longer saved. Choose another technician before booking.',
      );
    }
  }

  const canonicalCandidates = await db
    .collection('technicians')
    .where('serviceIds', 'array-contains', serviceId)
    .get();
  let candidateDocs = canonicalCandidates.docs;
  if (candidateDocs.length === 0 || preferredTechnicianId != null) {
    const allTechnicians = await db.collection('technicians').get();
    const candidateIds = new Set(candidateDocs.map((document) => document.id));
    candidateDocs = [
      ...candidateDocs,
      ...allTechnicians.docs.filter(
        (document) => !candidateIds.has(document.id),
      ),
    ];
  }
  const technicians = candidateDocs
    .map((document) => ({
      id: document.id,
      profile: document.data(),
    }))
    .filter(({ id, profile }) => {
      if (preferredTechnicianId == null) return true;
      return id === preferredTechnicianId ||
        profile.verificationStatus === 'approved' ||
        profile.isVerified === true;
    });

  const [reservationSnapshot, bookingSnapshot, pricingRules] = await Promise.all([
    db.collection('slot_reservations')
      .where('date', '==', appointmentDateKey)
      .get(),
    db.collection('bookings')
      .where('appointmentDateKey', '==', appointmentDateKey)
      .get(),
    loadActivePricingRules(db),
  ]);
  const reservations = reservationSnapshot.docs.map((document) =>
    document.data(),
  );
  const existingBookings = bookingSnapshot.docs.map((document) =>
    document.data(),
  );
  const availableTimes = [];
  const unavailableReasons = {};
  const savedTechnicianAvailableTimes = [];
  const pricingEstimatesByTime = {};

  for (const time of appointmentTimes) {
    const booking = {
      serviceId,
      latitude,
      longitude,
      appointmentDateKey,
      appointmentTime: time,
    };
    const eligible = technicians.filter(({ profile }) =>
      isEligibleTechnician(booking, profile),
    );
    const free = eligible.filter(({ id }) =>
      hasAvailableSlot(id, booking, reservations, existingBookings),
    );
    if (free.length > 0) {
      availableTimes.push(time);
      const estimates = free
        .map(({ profile }) =>
          bookingPricingSnapshot({
            booking,
            technician: profile,
            rules: pricingRules,
            distanceKm: distanceKm(
              latitude,
              longitude,
              profile.latitude,
              profile.longitude,
            ),
          })?.totalPaisa,
        )
        .filter((amount) => Number.isSafeInteger(amount) && amount > 0);
      if (estimates.length > 0) {
        const minimumPaisa = Math.min(...estimates);
        const maximumPaisa = Math.max(...estimates);
        pricingEstimatesByTime[time] = {
          currency: 'NPR',
          minimumPaisa,
          maximumPaisa,
          technicianCount: estimates.length,
        };
      }
    } else {
      unavailableReasons[time] =
        eligible.length === 0
          ? 'No eligible technician is working at this time.'
          : 'All eligible technicians already have an appointment at this time.';
    }
    if (
      preferredTechnicianId != null &&
      free.some(({ id }) => id === preferredTechnicianId)
    ) {
      savedTechnicianAvailableTimes.push(time);
    }
  }

  return {
    availableTimes,
    unavailableReasons,
    pricingEstimatesByTime,
    ...(preferredTechnicianId == null
      ? {}
      : {
          savedTechnicianAvailableTimes,
          savedTechnicianMessage:
            savedTechnicianAvailableTimes.length === availableTimes.length
              ? null
              : 'Your saved technician is unavailable for some times. Those times may be offered to other eligible technicians.',
        }),
  };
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

function parseAppointmentDateKey(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
    return null;
  }
  const date = new Date(`${value}T00:00:00+05:45`);
  return Number.isFinite(date.getTime()) && slotDateKey(date) === value
    ? date
    : null;
}

function validateAppointmentDateAndTime(dateKey, time) {
  const date = parseAppointmentDateKey(dateKey);
  const minutes = parseTime(time);
  if (date == null || minutes == null) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Choose a valid appointment date and time.',
    );
  }

  const todayKey = slotDateKey(new Date());
  if (dateKey < todayKey) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Choose an appointment date that is today or later.',
    );
  }
  if (dateKey === todayKey) {
    const parts = new Intl.DateTimeFormat('en-US', {
      timeZone: KATHMANDU_TIME_ZONE,
      hour: '2-digit',
      minute: '2-digit',
      hourCycle: 'h23',
    }).formatToParts(new Date());
    const nowMinutes =
      Number(parts.find((part) => part.type === 'hour')?.value ?? 0) * 60 +
      Number(parts.find((part) => part.type === 'minute')?.value ?? 0);
    if (minutes <= nowMinutes) {
      throw new BookingDispatchError(
        'invalid-argument',
        'Choose a future appointment time.',
      );
    }
  }
  return date;
}

function sameBookingDate(left, right) {
  return bookingDateKey(left) != null &&
    bookingDateKey(left) === bookingDateKey(right);
}

function sameBookingSlot(left, right) {
  return (
    sameBookingDate(left, right) &&
    parseTime(left.appointmentTime) != null &&
    parseTime(left.appointmentTime) === parseTime(right.appointmentTime)
  );
}

function hasPendingConflict(booking) {
  return PENDING_CONFLICT_STATUSES.has(booking.schedulingConflictStatus);
}

function notifyBookingParticipant(options, bookingId, eventType, title, body) {
  return sendUserNotification({
    ...options,
    bookingId,
    eventType,
    title,
    body,
  }).catch((error) => {
    console.error('Booking notification failed.', {
      bookingId,
      eventType,
      code: error?.code,
    });
  });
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
  releasePreferredTechnicianFallback = false,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof releasePreferredTechnicianFallback !== 'boolean') {
    throw new BookingDispatchError(
      'invalid-argument',
      'The saved-technician fallback choice must be a boolean.',
    );
  }
  const loaded = await loadPendingCustomerBooking({ db, uid, bookingId });
  const { bookingRef, booking, dispatchable } = loaded;
  if (!dispatchable) {
    const result = {
      status: booking.dispatchStatus ?? booking.status ?? 'not_dispatchable',
      offeredCount: Array.isArray(booking.offeredTechnicianIds)
        ? booking.offeredTechnicianIds.length
        : 0,
    };
    if (typeof booking.preferredTechnicianStatus === 'string') {
      result.preferredTechnicianStatus = booking.preferredTechnicianStatus;
    }
    return result;
  }

  const dateKey = bookingDateKey(booking);
  const [technicianSnapshot, reservationSnapshot, bookingSnapshot] =
    await Promise.all([
      db
        .collection('technicians')
        .where('serviceIds', 'array-contains', booking.serviceId)
        .get(),
      db.collection('slot_reservations').where('date', '==', dateKey).get(),
      db.collection('bookings')
        .where('appointmentDateKey', '==', dateKey)
        .get(),
    ]);
  const reservations = reservationSnapshot.docs.map((document) =>
    document.data(),
  );
  const existingBookings = bookingSnapshot.docs.map((document) =>
    document.data(),
  );
  const eligible = technicianSnapshot.docs.filter((document) =>
    isEligibleTechnician(booking, document.data()) &&
      hasAvailableSlot(document.id, booking, reservations, existingBookings),
  );
  const eligibleIds = new Set(eligible.map((document) => document.id));
  const preferredTechnicianId =
    typeof booking.preferredTechnicianId === 'string' &&
    booking.preferredTechnicianId.trim().length > 0
      ? booking.preferredTechnicianId.trim()
      : null;
  let preferredTechnicianIsSaved = false;
  if (
    preferredTechnicianId != null &&
    validDocumentId(preferredTechnicianId)
  ) {
    const favouriteSnapshot = await db
      .collection('users')
      .doc(uid)
      .collection('favourites')
      .doc(preferredTechnicianId)
      .get();
    preferredTechnicianIsSaved = favouriteSnapshot.exists;
  }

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
    const existingOffers = new Set(
      Array.isArray(current.offeredTechnicianIds)
        ? current.offeredTechnicianIds
        : [],
    );
    const declinedTechnicians = new Set(
      Array.isArray(current.declinedTechnicianIds)
        ? current.declinedTechnicianIds
        : [],
    );
    let preferredTechnicianStatus = null;
    if (preferredTechnicianId != null) {
      const preferredWasDeclined = declinedTechnicians.has(
        preferredTechnicianId,
      );
      if (!preferredTechnicianIsSaved) {
        preferredTechnicianStatus = 'not_saved';
      } else if (!eligibleIds.has(preferredTechnicianId)) {
        preferredTechnicianStatus = 'unavailable';
      } else if (preferredWasDeclined) {
        preferredTechnicianStatus = 'declined';
      } else if (
        releasePreferredTechnicianFallback ||
        current.preferredTechnicianFallbackReleased === true
      ) {
        preferredTechnicianStatus = 'fallback';
      } else {
        preferredTechnicianStatus = 'waiting';
      }
    }
    const targets = preferredTechnicianStatus === 'waiting'
      ? [preferredTechnicianId]
      : [...eligibleIds];
    const offeredTechnicianIds = [
      ...new Set([
        ...[...existingOffers].filter(
          (id) =>
            !declinedTechnicians.has(id) &&
            eligibleIds.has(id),
        ),
        ...targets.filter((id) => !declinedTechnicians.has(id)),
      ]),
    ];
    const newlyOffered = offeredTechnicianIds.filter(
      (id) => !existingOffers.has(id),
    );
    const dispatchStatus =
      offeredTechnicianIds.length > 0 ? 'offered' : 'no_eligible_technician';
    transaction.update(bookingRef, {
      dispatchStatus,
      offeredTechnicianIds,
      dispatchAttemptedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
      ...(preferredTechnicianId == null
        ? {}
        : {
            preferredTechnicianStatus,
            preferredTechnicianFallbackReleased:
              preferredTechnicianStatus !== 'waiting',
          }),
    });
    return {
      status: dispatchStatus,
      offeredCount: offeredTechnicianIds.length,
      newlyOffered,
      ...(preferredTechnicianId == null
        ? {}
        : { preferredTechnicianStatus }),
    };
  });

  if (result.status === 'offered') {
    const notifications = result.newlyOffered.map((technicianId) =>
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

  const { newlyOffered, ...response } = result;
  return response;
}

export async function acceptRegularBooking({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  expectedEstimateNpr,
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
  if (
    expectedEstimateNpr !== undefined &&
    expectedEstimateNpr !== null &&
    (typeof expectedEstimateNpr !== 'number' ||
      !Number.isFinite(expectedEstimateNpr) ||
      expectedEstimateNpr <= 0)
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'The reviewed estimate must be a positive amount or null.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const technicianRef = db.collection('technicians').doc(uid);
  const pricingRef = db.collection('pricing_rules').doc('default');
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
    const isAssignedLegacyBooking =
      booking.status === 'assigned' &&
      booking.assignedTechnicianId === uid;
    if (
      !isAssignedLegacyBooking &&
      (!OFFERABLE_BOOKING_STATUSES.has(booking.status) ||
        booking.assignedTechnicianId != null)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking is no longer available to accept.',
      );
    }
    if (
      !isAssignedLegacyBooking &&
      (!Array.isArray(booking.offeredTechnicianIds) ||
        !booking.offeredTechnicianIds.includes(uid))
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'This booking was not offered to your technician account.',
      );
    }
    validateBookingForDispatch(booking);

    const technicianSnapshot = await transaction.get(technicianRef);
    const pricingRulesSnapshot = await transaction.get(pricingRef);
    if (!technicianSnapshot.exists || technicianSnapshot.data() == null) {
      throw new BookingDispatchError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }
    const technician = technicianSnapshot.data();
    const pricingRules = pricingRulesSnapshot.exists
      ? activePricingRules(pricingRulesSnapshot.data())
      : {};
    if (!isEligibleTechnician(booking, technician)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'Your approval, service, availability, coverage, or working hours no longer match this booking.',
      );
    }
    const needsInspection = needsInspectionQuotation(booking);
    const pricingSnapshot = needsInspection ? null : bookingPricingSnapshot({
      booking,
      technician,
      rules: pricingRules,
      distanceKm: distanceKm(
        booking.latitude,
        booking.longitude,
        technician.latitude,
        technician.longitude,
      ),
    });
    const estimate = needsInspection
      ? { amount: null, basis: null }
      : pricingSnapshot == null
        ? estimateBookingPrice(booking, technician, pricingRules)
        : {
          amount: pricingSnapshot.totalNpr,
          basis: pricingSnapshot.basis,
        };
    if (
      expectedEstimateNpr !== undefined &&
      expectedEstimateNpr !== estimate.amount
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The estimate changed. Return to booking offers and review the updated estimate before accepting.',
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
    const currentReservation = reservationSnapshot.data();
    const reservationBelongsToBooking =
      reservationSnapshot.exists &&
      currentReservation?.bookingId === bookingId &&
      currentReservation?.technicianId === uid;
    if (
      (reservationSnapshot.exists && !reservationBelongsToBooking) ||
      hasConflictingBooking
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'Another booking already occupies this appointment time.',
      );
    }

    if (!reservationSnapshot.exists) {
      transaction.set(reservationRef, {
        bookingId,
        technicianId: uid,
        date: bookingDateKey(booking),
        time: booking.appointmentTime,
        reservedAt: fieldValue.serverTimestamp(),
      });
    }
    transaction.update(bookingRef, {
      status: 'accepted',
      assignedTechnicianId: uid,
      offeredTechnicianIds: [],
      dispatchStatus: 'accepted',
      preferredTechnicianId: null,
      preferredTechnicianStatus: null,
      preferredTechnicianFallbackReleased: false,
      estimatedTotalNpr: needsInspection
        ? null
        : pricingSnapshot?.totalNpr ?? estimate.amount,
      estimatedTotalPaisa: needsInspection
        ? null
        : pricingSnapshot?.totalPaisa ?? booking.estimatedTotalPaisa ?? null,
      estimatedCostBasis: estimate.basis,
      ...(needsInspection || pricingSnapshot == null ? {} : { pricingSnapshot }),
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

export async function declineRegularBooking({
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
  const result = await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(bookingRef);
    if (!snapshot.exists || snapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = snapshot.data();
    if (
      Array.isArray(booking.declinedTechnicianIds) &&
      booking.declinedTechnicianIds.includes(uid) &&
      booking.assignedTechnicianId !== uid &&
      !booking.offeredTechnicianIds?.includes(uid)
    ) {
      return { status: 'declined', bookingId, alreadyDeclined: true };
    }
    if (
      !OFFERABLE_BOOKING_STATUSES.has(booking.status) ||
      booking.assignedTechnicianId != null
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking is no longer available to decline.',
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

    const declinedTechnicianIds = [
      ...new Set([
        ...(Array.isArray(booking.declinedTechnicianIds)
          ? booking.declinedTechnicianIds
          : []),
        uid,
      ]),
    ];
    const offeredTechnicianIds = booking.offeredTechnicianIds.filter(
      (technicianId) => technicianId !== uid,
    );
    const declinedPreferredTechnician =
      booking.preferredTechnicianId === uid &&
      booking.preferredTechnicianStatus === 'waiting';
    transaction.update(bookingRef, {
      declinedTechnicianIds,
      offeredTechnicianIds,
      dispatchStatus:
        offeredTechnicianIds.length > 0
          ? 'offered'
          : 'no_eligible_technician',
      ...(declinedPreferredTechnician
        ? {
            preferredTechnicianStatus: 'declined',
            preferredTechnicianFallbackReleased: true,
          }
        : {}),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'declined',
      bookingId,
      ...(declinedPreferredTechnician
        ? { fallbackCustomerId: booking.customerId }
        : {}),
    };
  });
  if (result.fallbackCustomerId == null) return result;

  try {
    const fallback = await dispatchRegularBooking({
      db,
      fieldValue,
      messaging,
      uid: result.fallbackCustomerId,
      bookingId,
      releasePreferredTechnicianFallback: true,
    });
    return {
      status: result.status,
      bookingId,
      fallbackDispatchStatus: fallback.status,
    };
  } catch (error) {
    console.error('Saved-technician fallback after decline failed.', {
      bookingId,
      code: error?.code,
    });
    return {
      status: result.status,
      bookingId,
      fallbackDispatchStatus: 'retry_required',
    };
  }
}

export async function reportRegularBookingConflict({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  reason,
  proposedDateKey,
  proposedTime,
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
  if (
    typeof reason !== 'string' ||
    reason.trim().length === 0 ||
    reason.trim().length > 500
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Enter a scheduling conflict reason of 1 to 500 characters.',
    );
  }

  const hasProposedDate = proposedDateKey != null;
  const hasProposedTime = proposedTime != null;
  if (hasProposedDate !== hasProposedTime) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Provide both a proposed date and time, or neither.',
    );
  }
  let proposedDate = null;
  if (hasProposedDate) {
    proposedDate = validateAppointmentDateAndTime(
      proposedDateKey,
      proposedTime,
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const conflictId = randomUUID();
  const conflictRef = db.collection('scheduling_conflicts').doc(conflictId);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.assignedTechnicianId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the assigned technician can report this scheduling conflict.',
      );
    }
    if (
      !CUSTOMER_MANAGEABLE_BOOKING_STATUSES.has(booking.status) ||
      TERMINAL_BOOKING_STATUSES.has(booking.status)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking is no longer active.',
      );
    }
    if (hasPendingConflict(booking)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking already has a conflict waiting for the customer.',
      );
    }

    const technicianRef = db.collection('technicians').doc(uid);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!technicianSnapshot.exists || technicianSnapshot.data() == null) {
      throw new BookingDispatchError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }
    const technician = technicianSnapshot.data();
    if (
      technician.verificationStatus !== 'approved' &&
      technician.isVerified !== true
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'An approved technician profile is required.',
      );
    }

    if (proposedDate != null) {
      const proposedBooking = {
        ...booking,
        appointmentDate: proposedDate,
        appointmentDateKey: proposedDateKey,
        appointmentTime: proposedTime,
      };
      validateBookingForDispatch(proposedBooking);
      if (
        sameBookingSlot(proposedBooking, booking) ||
        !isEligibleTechnician(proposedBooking, technician)
      ) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The proposed time is not available within the assigned technician’s service hours and coverage.',
        );
      }

      const reservationRef = db
        .collection('slot_reservations')
        .doc(slotDocumentId(uid, proposedBooking, proposedTime));
      const reservationSnapshot = await transaction.get(reservationRef);
      const existingBookings = await transaction.get(
        db.collection('bookings').where('assignedTechnicianId', '==', uid),
      );
      const hasConflictingBooking = existingBookings.docs.some((document) => {
        const current = document.data();
        return (
          document.id !== bookingId &&
          sameBookingSlot(current, proposedBooking) &&
          !TERMINAL_BOOKING_STATUSES.has(current.status)
        );
      });
      if (reservationSnapshot.exists || hasConflictingBooking) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The proposed appointment slot is already booked. Choose another time.',
        );
      }
    }

    const now = fieldValue.serverTimestamp();
    const conflict = {
      bookingId,
      technicianId: uid,
      customerId: booking.customerId,
      serviceTitle: booking.serviceTitle || booking.serviceName || 'Service booking',
      reason: reason.trim(),
      proposedDateKey: proposedDateKey ?? null,
      proposedTime: proposedTime ?? null,
      status: 'pending_customer_response',
      createdAt: now,
      updatedAt: now,
    };
    transaction.update(bookingRef, {
      schedulingConflictReason: reason.trim(),
      schedulingConflictStatus: 'pending_customer_response',
      schedulingConflictProposedDateKey: proposedDateKey ?? null,
      schedulingConflictProposedTime: proposedTime ?? null,
      schedulingConflictId: conflictId,
      updatedAt: now,
    });
    transaction.set(conflictRef, conflict);
    return { customerId: booking.customerId };
  });

  await notifyBookingParticipant(
    { db, messaging, fieldValue, recipientUid: result.customerId },
    bookingId,
    'booking_scheduling_conflict',
    'Technician reported a scheduling issue',
    'Review the technician’s reason and proposed time. Accept or reject the proposal, choose a different time, or cancel; your current appointment remains unchanged until you decide.',
  );
  return { status: 'pending_customer_response', bookingId };
}

export async function respondToRegularBookingConflict({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  decision,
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
  if (decision !== 'accept' && decision !== 'reject') {
    throw new BookingDispatchError(
      'invalid-argument',
      'Choose whether to accept or reject the proposed appointment.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the booking customer can respond to this scheduling proposal.',
      );
    }
    if (
      !CUSTOMER_MANAGEABLE_BOOKING_STATUSES.has(booking.status) ||
      !hasPendingConflict(booking)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'There is no pending scheduling proposal for this booking.',
      );
    }

    const conflictId = validDocumentId(booking.schedulingConflictId)
      ? booking.schedulingConflictId
      : bookingId;
    const conflictRef = db
      .collection('scheduling_conflicts')
      .doc(conflictId);
    const conflictSnapshot = await transaction.get(conflictRef);
    const conflict = conflictSnapshot.data();
    if (
      !conflictSnapshot.exists ||
      !PENDING_CONFLICT_STATUSES.has(conflict?.status)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The scheduling proposal is no longer pending.',
      );
    }
    const technicianId = booking.assignedTechnicianId;
    if (typeof technicianId !== 'string' || technicianId.trim().length === 0) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The assigned technician could not be verified.',
      );
    }
    if (
      conflict.bookingId !== bookingId ||
      conflict.customerId !== uid ||
      conflict.technicianId !== technicianId
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The scheduling proposal does not match the current booking participants.',
      );
    }

    const now = fieldValue.serverTimestamp();
    if (decision === 'reject') {
      transaction.update(bookingRef, {
        schedulingConflictStatus: 'rejected',
        schedulingConflictProposedDateKey: null,
        schedulingConflictProposedTime: null,
        updatedAt: now,
      });
      transaction.update(conflictRef, {
        status: 'rejected',
        respondedAt: now,
        respondedBy: uid,
        updatedAt: now,
      });
      return {
        status: 'rejected',
        bookingId,
        technicianId,
      };
    }

    const proposedDateKey = conflict.proposedDateKey;
    const proposedTime = conflict.proposedTime;
    const proposedDate = validateAppointmentDateAndTime(
      proposedDateKey,
      proposedTime,
    );
    const proposedBooking = {
      ...booking,
      appointmentDate: proposedDate,
      appointmentDateKey: proposedDateKey,
      appointmentTime: proposedTime,
    };
    validateBookingForDispatch(proposedBooking);
    if (sameBookingSlot(proposedBooking, booking)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The proposed appointment must differ from the current appointment.',
      );
    }

    const technicianRef = db.collection('technicians').doc(technicianId);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!technicianSnapshot.exists || technicianSnapshot.data() == null) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The assigned technician profile could not be verified.',
      );
    }
    const technician = technicianSnapshot.data();
    if (
      (technician.verificationStatus !== 'approved' &&
        technician.isVerified !== true) ||
      !isEligibleTechnician(proposedBooking, technician)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The technician is no longer eligible for the proposed time.',
      );
    }

    const newReservationRef = db
      .collection('slot_reservations')
      .doc(slotDocumentId(technicianId, proposedBooking, proposedTime));
    const [
      newReservationSnapshot,
      reservations,
      existingBookings,
    ] = await Promise.all([
      transaction.get(newReservationRef),
      transaction.get(
        db.collection('slot_reservations').where('bookingId', '==', bookingId),
      ),
      transaction.get(
        db
          .collection('bookings')
          .where('assignedTechnicianId', '==', technicianId),
      ),
    ]);
    const hasConflictingBooking = existingBookings.docs.some((document) => {
      const current = document.data();
      return (
        document.id !== bookingId &&
        sameBookingSlot(current, proposedBooking) &&
        !TERMINAL_BOOKING_STATUSES.has(current.status)
      );
    });
    if (newReservationSnapshot.exists || hasConflictingBooking) {
      throw new BookingDispatchError(
        'failed-precondition',
        'That appointment slot has been taken. Choose another time.',
      );
    }
    if (
      reservations.docs.length !== 1 ||
      reservations.docs[0].data().technicianId !== technicianId
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The current appointment reservation could not be verified. Contact support before rescheduling.',
      );
    }

    for (const reservation of reservations.docs) {
      transaction.delete(
        db.collection('slot_reservations').doc(reservation.id),
      );
    }
    transaction.set(newReservationRef, {
      bookingId,
      technicianId,
      date: proposedDateKey,
      time: proposedTime,
      reservedAt: now,
    });
    transaction.update(bookingRef, {
      appointmentDate: proposedDate,
      appointmentDateKey: proposedDateKey,
      appointmentTime: proposedTime,
      schedulingConflictStatus: 'rescheduled',
      schedulingConflictProposedDateKey: null,
      schedulingConflictProposedTime: null,
      updatedAt: now,
    });
    transaction.update(conflictRef, {
      status: 'accepted',
      respondedAt: now,
      respondedBy: uid,
      resolvedAt: now,
      updatedAt: now,
    });
    return {
      status: 'accepted',
      bookingId,
      technicianId,
      appointmentDateKey: proposedDateKey,
      appointmentTime: proposedTime,
    };
  });

  await notifyBookingParticipant(
    { db, messaging, fieldValue, recipientUid: result.technicianId },
    bookingId,
    result.status === 'accepted'
      ? 'booking_schedule_proposal_accepted'
      : 'booking_schedule_proposal_rejected',
    result.status === 'accepted'
      ? 'Customer accepted the new appointment time'
      : 'Customer rejected the proposed appointment time',
    result.status === 'accepted'
      ? `The appointment is now scheduled for ${result.appointmentDateKey} at ${result.appointmentTime}.`
      : 'The customer rejected the proposed time. The original appointment remains scheduled.',
  );
  return { status: result.status, bookingId };
}

export async function rescheduleRegularBooking({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  appointmentDateKey: requestedDateKey,
  appointmentTime,
  reason,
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
  const appointmentDate = validateAppointmentDateAndTime(
    requestedDateKey,
    appointmentTime,
  );
  if (
    reason != null &&
    (typeof reason !== 'string' ||
      reason.trim().length === 0 ||
      reason.trim().length > 500)
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Enter a rescheduling reason of 1 to 500 characters.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'You are not authorized to reschedule this booking.',
      );
    }
    if (!CUSTOMER_MANAGEABLE_BOOKING_STATUSES.has(booking.status)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking can no longer be rescheduled.',
      );
    }
    if (
      sameBookingSlot(
        booking,
        {
          appointmentDate,
          appointmentDateKey: requestedDateKey,
          appointmentTime,
        },
      )
    ) {
      throw new BookingDispatchError(
        'invalid-argument',
        'Choose a different appointment date or time.',
      );
    }

    const technicianId =
      typeof booking.assignedTechnicianId === 'string' &&
      booking.assignedTechnicianId.trim().length > 0
        ? booking.assignedTechnicianId
        : null;
    const conflictId = validDocumentId(booking.schedulingConflictId)
      ? booking.schedulingConflictId
      : bookingId;
    const conflictRef = db
      .collection('scheduling_conflicts')
      .doc(conflictId);
    const conflictSnapshot = await transaction.get(conflictRef);
    let technician = null;
    let existingBookings = null;
    let reservations = null;
    let newReservationSnapshot = null;
    let newReservationRef = null;

    if (technicianId != null) {
      const technicianSnapshot = await transaction.get(
        db.collection('technicians').doc(technicianId),
      );
      if (!technicianSnapshot.exists || technicianSnapshot.data() == null) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The assigned technician profile could not be verified.',
        );
      }
      technician = technicianSnapshot.data();
      const proposedBooking = {
        ...booking,
        appointmentDate,
        appointmentDateKey: requestedDateKey,
        appointmentTime,
      };
      validateBookingForDispatch(proposedBooking);
      if (!isEligibleTechnician(proposedBooking, technician)) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The assigned technician is not available for that date and time. Please choose another slot.',
        );
      }

      newReservationRef = db
        .collection('slot_reservations')
        .doc(slotDocumentId(technicianId, proposedBooking, appointmentTime));
      newReservationSnapshot = await transaction.get(newReservationRef);
      reservations = await transaction.get(
        db.collection('slot_reservations').where('bookingId', '==', bookingId),
      );
      existingBookings = await transaction.get(
        db.collection('bookings').where('assignedTechnicianId', '==', technicianId),
      );
    }

    const proposedBooking = {
      ...booking,
      appointmentDate,
      appointmentDateKey: requestedDateKey,
      appointmentTime,
    };
    const hasConflictingBooking =
      existingBookings?.docs.some((document) => {
        const current = document.data();
        return (
          document.id !== bookingId &&
          sameBookingSlot(current, proposedBooking) &&
          !TERMINAL_BOOKING_STATUSES.has(current.status)
        );
      }) ?? false;
    if (newReservationSnapshot?.exists || hasConflictingBooking) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This appointment slot is already booked. Please select another time.',
      );
    }
    if (
      technicianId != null &&
      (reservations == null ||
        reservations.docs.length !== 1 ||
        reservations.docs[0].data().technicianId !== technicianId)
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The current appointment reservation could not be verified. Contact support before rescheduling.',
      );
    }

    const now = fieldValue.serverTimestamp();
    const conflictIsPending = hasPendingConflict(booking);
    const update = {
      appointmentDate,
      appointmentDateKey: requestedDateKey,
      appointmentTime,
      status: technicianId == null ? 'rescheduled' : booking.status,
      updatedAt: now,
    };
    if (reason != null) update.rescheduleReason = reason.trim();
    if (technicianId == null) {
      update.offeredTechnicianIds = [];
      update.dispatchStatus = 'pending';
    }
    if (conflictIsPending) {
      update.schedulingConflictStatus = 'rescheduled';
      update.schedulingConflictProposedDateKey = null;
      update.schedulingConflictProposedTime = null;
    }

    if (technicianId != null) {
      for (const reservation of reservations.docs) {
        transaction.delete(
          db.collection('slot_reservations').doc(reservation.id),
        );
      }
      transaction.set(newReservationRef, {
        bookingId,
        technicianId,
        date: requestedDateKey,
        time: appointmentTime,
        reservedAt: now,
      });
    }
    transaction.update(bookingRef, update);
    if (conflictIsPending && conflictSnapshot.exists) {
      transaction.update(conflictRef, {
        status: 'rescheduled',
        proposedDateKey: requestedDateKey,
        proposedTime: appointmentTime,
        resolvedAt: now,
        updatedAt: now,
      });
    }
    return { technicianId, customerId: booking.customerId, assigned: technicianId != null };
  });

  if (result.assigned) {
    await notifyBookingParticipant(
      { db, messaging, fieldValue, recipientUid: result.technicianId },
      bookingId,
      'booking_rescheduled',
      'Customer rescheduled an appointment',
      'The customer selected a new appointment time. Check the updated job schedule.',
    );
  }

  let dispatchStatus = null;
  if (!result.assigned) {
    try {
      dispatchStatus = (
        await dispatchRegularBooking({
          db,
          fieldValue,
          messaging,
          uid,
          bookingId,
        })
      ).status;
    } catch (error) {
      console.error('Rescheduled booking dispatch failed.', {
        bookingId,
        code: error?.code,
      });
    }
  }
  return { status: 'rescheduled', bookingId, dispatchStatus };
}

export async function cancelRegularBooking({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  reason,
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
  if (
    typeof reason !== 'string' ||
    reason.trim().length === 0 ||
    reason.trim().length > 500
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Enter a cancellation reason of 1 to 500 characters.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'You are not authorized to cancel this booking.',
      );
    }
    if (!CUSTOMER_MANAGEABLE_BOOKING_STATUSES.has(booking.status)) {
      throw new BookingDispatchError(
        'failed-precondition',
        'This booking can no longer be cancelled.',
      );
    }

    const conflictId = validDocumentId(booking.schedulingConflictId)
      ? booking.schedulingConflictId
      : bookingId;
    const conflictRef = db
      .collection('scheduling_conflicts')
      .doc(conflictId);
    const [reservations, conflict] = await Promise.all([
      transaction.get(
        db.collection('slot_reservations').where('bookingId', '==', bookingId),
      ),
      transaction.get(conflictRef),
    ]);
    const technicianId =
      typeof booking.assignedTechnicianId === 'string' &&
      booking.assignedTechnicianId.trim().length > 0
        ? booking.assignedTechnicianId
        : null;
    for (const reservation of reservations.docs) {
      if (
        reservation.data().bookingId !== bookingId ||
        (technicianId != null &&
          reservation.data().technicianId !== technicianId)
      ) {
        throw new BookingDispatchError(
          'failed-precondition',
          'The booking slot reservation could not be verified. Contact support.',
        );
      }
    }

    const now = fieldValue.serverTimestamp();
    transaction.update(bookingRef, {
      status: 'cancelled',
      cancellationReason: reason.trim(),
      cancelledAt: now,
      updatedAt: now,
      offeredTechnicianIds: [],
      ...(booking.schedulingConflictStatus == null
        ? {}
        : { schedulingConflictStatus: 'cancelled' }),
    });
    for (const reservation of reservations.docs) {
      transaction.delete(
        db.collection('slot_reservations').doc(reservation.id),
      );
    }
    if (conflict.exists) {
      transaction.update(conflictRef, {
        status: 'cancelled',
        resolvedAt: now,
        updatedAt: now,
      });
    }
    return { technicianId };
  });

  if (result.technicianId != null) {
    await notifyBookingParticipant(
      { db, messaging, fieldValue, recipientUid: result.technicianId },
      bookingId,
      'booking_cancelled',
      'Customer cancelled an appointment',
      'The customer cancelled this booking. Its reserved appointment slot has been released.',
    );
  }
  return { status: 'cancelled', bookingId };
}

export async function startRegularBooking({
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
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (
      booking.status === 'in_progress' &&
      booking.assignedTechnicianId === uid
    ) {
      return {
        status: 'in_progress',
        bookingId,
        alreadyStarted: true,
        customerId: booking.customerId,
      };
    }
    if (
      booking.assignedTechnicianId !== uid ||
      booking.status !== 'accepted'
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the assigned technician can start an accepted booking.',
      );
    }
    if (
      String(booking.problemId ?? '').endsWith('_other') &&
      booking.pricingStatus !== 'confirmed'
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The customer must approve the labour quotation before work can start.',
      );
    }
    const technicianSnapshot = await transaction.get(
      db.collection('technicians').doc(uid),
    );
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

    transaction.update(bookingRef, {
      status: 'in_progress',
      startedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'in_progress',
      bookingId,
      alreadyStarted: false,
      customerId: booking.customerId,
    };
  });
  if (!result.alreadyStarted) {
    await notifyBookingParticipant(
      { db, messaging, fieldValue, recipientUid: result.customerId },
      bookingId,
      'booking_started',
      'Technician started your job',
      'The technician has started the service for your booking.',
    );
  }
  return result;
}

export async function completeRegularBooking({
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
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (
      booking.assignedTechnicianId === uid &&
      (booking.status === 'completion_pending_customer' ||
        booking.status === 'completed')
    ) {
      return {
        status: booking.status,
        bookingId,
        alreadySubmitted: true,
        customerId: booking.customerId,
      };
    }
    if (
      booking.assignedTechnicianId !== uid ||
      booking.status !== 'in_progress'
    ) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the assigned technician can submit completion for an in-progress job.',
      );
    }
    const technicianSnapshot = await transaction.get(
      db.collection('technicians').doc(uid),
    );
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
    const charges = await transaction.get(
      db
        .collection('additional_charge_requests')
        .where('bookingId', '==', bookingId),
    );
    if (
      charges.docs.some(
        (charge) =>
          String(charge.data()?.status ?? '').toLowerCase() === 'pending',
      )
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'Resolve pending additional charge requests before completing the job.',
      );
    }
    const reservations = await transaction.get(
      db.collection('slot_reservations').where('bookingId', '==', bookingId),
    );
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
      status: 'completion_pending_customer',
      technicianCompleted: true,
      technicianCompletedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'completion_pending_customer',
      bookingId,
      alreadySubmitted: false,
      customerId: booking.customerId,
    };
  });
  if (!result.alreadySubmitted) {
    await notifyBookingParticipant(
      { db, messaging, fieldValue, recipientUid: result.customerId },
      bookingId,
      'booking_completion_submitted',
      'Service completion needs your confirmation',
      'The technician marked the job complete. Review the work and confirm completion or report a problem.',
    );
  }
  return {
    status: result.status,
    bookingId: result.bookingId,
    alreadySubmitted: result.alreadySubmitted,
  };
}

export async function confirmRegularBookingCompletion({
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
  const paymentRef = db.collection('payments').doc(`booking_${bookingId}`);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the booking customer can confirm completion.',
      );
    }
    if (
      booking.status === 'completed' &&
      booking.customerCompleted === true
    ) {
      return {
        status: 'completed',
        bookingId,
        alreadyConfirmed: true,
        technicianId: booking.assignedTechnicianId,
      };
    }
    if (
      booking.status !== 'completion_pending_customer' ||
      booking.technicianCompleted !== true ||
      typeof booking.assignedTechnicianId !== 'string'
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'The technician must submit job completion before you can confirm it.',
      );
    }

    await createPendingCompletionPayment({
      db,
      fieldValue,
      transaction,
      paymentRef,
      jobId: bookingId,
      jobType: 'booking',
      technicianId: booking.assignedTechnicianId,
      serviceTitle: booking.serviceTitle || booking.serviceName || 'Service booking',
      baseAmount: booking.confirmedLabourPrice ?? booking.estimatedTotalNpr,
      baseAmountPaisa:
        booking.confirmedLabourPricePaisa ?? booking.estimatedTotalPaisa,
    });
    transaction.update(bookingRef, {
      status: 'completed',
      customerCompleted: true,
      customerCompletedAt: fieldValue.serverTimestamp(),
      completedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'completed',
      bookingId,
      alreadyConfirmed: false,
      technicianId: booking.assignedTechnicianId,
    };
  });
  if (!result.alreadyConfirmed) {
    await notifyBookingParticipant(
      { db, messaging, fieldValue, recipientUid: result.technicianId },
      bookingId,
      'booking_completion_confirmed',
      'Customer confirmed the completed job',
      'The customer confirmed completion. The final payable amount is recorded as pending payment.',
    );
  }
  return result;
}

export async function disputeRegularBookingCompletion({
  db,
  fieldValue,
  messaging,
  uid,
  bookingId,
  reason,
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
  if (
    typeof reason !== 'string' ||
    reason.trim().length < 10 ||
    reason.trim().length > 1000
  ) {
    throw new BookingDispatchError(
      'invalid-argument',
      'Describe the problem in 10 to 1,000 characters.',
    );
  }

  const bookingRef = db.collection('bookings').doc(bookingId);
  const result = await db.runTransaction(async (transaction) => {
    const bookingSnapshot = await transaction.get(bookingRef);
    if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
      throw new BookingDispatchError('not-found', 'The booking was not found.');
    }
    const booking = bookingSnapshot.data();
    if (booking.customerId !== uid) {
      throw new BookingDispatchError(
        'permission-denied',
        'Only the booking customer can report a completion problem.',
      );
    }
    if (
      booking.status !== 'completion_pending_customer' ||
      booking.technicianCompleted !== true
    ) {
      throw new BookingDispatchError(
        'failed-precondition',
        'A problem can only be reported after the technician submits completion.',
      );
    }
    transaction.update(bookingRef, {
      status: 'disputed',
      disputeReason: reason.trim(),
      disputedBy: uid,
      disputedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return {
      status: 'disputed',
      bookingId,
      technicianId: booking.assignedTechnicianId,
    };
  });
  await notifyBookingParticipant(
    { db, messaging, fieldValue, recipientUid: result.technicianId },
    bookingId,
    'booking_disputed',
    'Customer reported a problem',
    `The customer reported a problem with the completed service: ${reason.trim()}`,
  );
  return { status: result.status, bookingId: result.bookingId };
}

export async function getRegularBookingPaymentSummary({ db, uid, bookingId }) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new BookingDispatchError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  if (!validDocumentId(bookingId)) {
    throw new BookingDispatchError(
      'invalid-argument',
      'A valid booking ID is required.',
    );
  }

  const bookingSnapshot = await db.collection('bookings').doc(bookingId).get();
  if (!bookingSnapshot.exists || bookingSnapshot.data() == null) {
    throw new BookingDispatchError('not-found', 'The booking was not found.');
  }
  const booking = bookingSnapshot.data();
  if (
    booking.customerId !== uid &&
    booking.assignedTechnicianId !== uid
  ) {
    throw new BookingDispatchError(
      'permission-denied',
      'Only a booking participant can view its final amount.',
    );
  }

  const paymentSnapshot = await db
    .collection('payments')
    .doc(`booking_${bookingId}`)
    .get();
  if (!paymentSnapshot.exists || paymentSnapshot.data() == null) {
    return { payment: null };
  }
  const payment = paymentSnapshot.data();
  return {
    payment: {
      grossAmountPaisa:
        Number.isSafeInteger(payment.grossAmountPaisa) &&
          payment.grossAmountPaisa >= 0
          ? payment.grossAmountPaisa
          : null,
      paymentStatus:
        typeof payment.paymentStatus === 'string'
          ? payment.paymentStatus
          : null,
    },
  };
}

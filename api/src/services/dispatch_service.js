import { randomUUID } from 'node:crypto';

import { sendUserNotification } from './notification_service.js';
import { createPendingCompletionPayment } from './completion_payment_service.js';
import {
  activePricingRules,
  calculatePricingSnapshot,
  loadActivePricingRules,
} from './pricing_service.js';

const SERVICE_ID_BY_CATEGORY = new Map([
  ['plumbing', 'plumbing'],
  ['pipe repair', 'plumbing'],
  ['drain cleaning', 'plumbing'],
  ['burst pipe / flooding', 'plumbing'],
  ['plumbing & flooding', 'plumbing'],
  ['plumbing and flooding', 'plumbing'],
  ['plumbing burst', 'plumbing'],
  ['electrical', 'electrical'],
  ['electrical repair', 'electrical'],
  ['electrical spark / blackout', 'electrical'],
  ['electrical & power outage', 'electrical'],
  ['electrical and power outage', 'electrical'],
  ['electrical hazard', 'electrical'],
  ['heating ac', 'heating_ac'],
  ['heating and ac', 'heating_ac'],
  ['ac repair', 'heating_ac'],
  ['air conditioning', 'heating_ac'],
  ['heating_ac', 'heating_ac'],
  ['appliances', 'appliances'],
  ['carpentry', 'carpentry'],
  ['painting', 'painting'],
]);

const STATUS_TRANSITIONS = new Map([
  ['assigned', new Set(['accepted'])],
  ['accepted', new Set(['en_route'])],
  ['en_route', new Set(['arrived'])],
  ['arrived', new Set(['completed'])],
]);
const LOCATION_SHARING_STATUSES = new Set(['accepted', 'en_route', 'arrived']);
const LOCATION_EXPIRY_MILLISECONDS = 2 * 60 * 1000;

function isApprovedTechnician(technician) {
  return (
    technician?.verificationStatus === 'approved' ||
    technician?.isVerified === true
  );
}

export class DispatchError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'DispatchError';
    this.code = code;
  }
}

export function serviceIdForEmergencyCategory(category) {
  if (typeof category !== 'string') return null;
  const raw = category.trim().toLowerCase();
  const canonical = raw.replaceAll(/[_-]+/g, '_');
  if (
    ['plumbing', 'electrical', 'heating_ac', 'appliances', 'carpentry', 'painting']
      .includes(canonical)
  ) {
    return canonical;
  }
  const normalized = raw
    .trim()
    .toLowerCase()
    .replaceAll(/[_-]+/g, ' ')
    .replaceAll('&', ' and ')
    .replaceAll(/\s+/g, ' ')
    .trim();
  return SERVICE_ID_BY_CATEGORY.get(normalized) ?? null;
}

function technicianProvidesService(technician, requiredServiceId) {
  return (
    Array.isArray(technician.serviceIds) &&
    technician.serviceIds.some(
      (serviceId) =>
        typeof serviceId === 'string' &&
        serviceIdForEmergencyCategory(serviceId) === requiredServiceId,
    )
  );
}

export function isValidCoordinate(latitude, longitude) {
  return (
    typeof latitude === 'number' &&
    Number.isFinite(latitude) &&
    latitude >= -90 &&
    latitude <= 90 &&
    typeof longitude === 'number' &&
    Number.isFinite(longitude) &&
    longitude >= -180 &&
    longitude <= 180
  );
}

function hasValidDispatchRequest(request) {
  if (
    typeof request.customerId !== 'string' ||
    request.customerId.trim().length === 0
  ) {
    return false;
  }
  return isValidCoordinate(request.latitude, request.longitude);
}

export function distanceKm(latitudeA, longitudeA, latitudeB, longitudeB) {
  const radians = (degrees) => (degrees * Math.PI) / 180;
  const latitudeDifference = radians(latitudeB - latitudeA);
  const longitudeDifference = radians(longitudeB - longitudeA);
  const haversine =
    Math.sin(latitudeDifference / 2) ** 2 +
    Math.cos(radians(latitudeA)) *
      Math.cos(radians(latitudeB)) *
      Math.sin(longitudeDifference / 2) ** 2;
  const boundedHaversine = Math.min(1, haversine);
  const centralAngle =
    2 *
    Math.atan2(
      Math.sqrt(boundedHaversine),
      Math.sqrt(1 - boundedHaversine),
    );
  return 6371 * centralAngle;
}

export async function quoteEmergencyPrice({
  db,
  fieldValue,
  uid,
  category,
  latitude,
  longitude,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  const serviceId = serviceIdForEmergencyCategory(category);
  if (serviceId == null || !isValidCoordinate(latitude, longitude)) {
    throw new DispatchError(
      'invalid-argument',
      'Choose a supported emergency service and valid location.',
    );
  }

  const request = { customerId: uid, category, latitude, longitude };
  const canonicalSnapshot = await db
    .collection('technicians')
    .where('serviceIds', 'array-contains', serviceId)
    .get();
  let technicianDocs = canonicalSnapshot.docs;
  let candidates = rankedEligibleTechnicians(
    request,
    technicianDocs,
    serviceId,
  );
  if (candidates.length === 0) {
    const allTechnicians = await db.collection('technicians').get();
    technicianDocs = allTechnicians.docs;
    candidates = rankedEligibleTechnicians(request, technicianDocs, serviceId);
  }
  if (candidates.length === 0) {
    return { status: 'no_eligible_technician', serviceId };
  }

  const pricingRules = await loadActivePricingRules(db);
  const techniciansById = new Map(
    technicianDocs.map((document) => [document.id, document.data()]),
  );
  const estimates = candidates
    .map((candidate) => {
      const technician = techniciansById.get(candidate.id);
      return technician == null
        ? null
        : calculatePricingSnapshot({
            technician,
            serviceId,
            rules: pricingRules,
            distanceKm: candidate.distance,
            urgencyLevel: 'emergency',
            scheduledAt: new Date(),
          });
    })
    .filter((snapshot) => snapshot != null);
  if (estimates.length !== candidates.length) {
    return { status: 'estimate_unavailable', serviceId };
  }

  const componentValues = new Map();
  for (const estimate of estimates) {
    for (const component of estimate.components) {
      if (!componentValues.has(component.key)) {
        componentValues.set(component.key, {
          label: component.label,
          values: [],
        });
      }
    }
  }
  for (const estimate of estimates) {
    const amounts = new Map(
      estimate.components.map((component) => [
        component.key,
        component.amountPaisa,
      ]),
    );
    for (const [key, component] of componentValues) {
      component.values.push(amounts.get(key) ?? 0);
    }
  }
  const minimumPaisa = estimates.reduce(
    (minimum, snapshot) => Math.min(minimum, snapshot.totalPaisa),
    Number.POSITIVE_INFINITY,
  );
  const maximumPaisa = estimates.reduce(
    (maximum, snapshot) => Math.max(maximum, snapshot.totalPaisa),
    0,
  );

  const quoteId = randomUUID();
  const quote = {
    status: 'available',
    serviceId,
    currency: 'NPR',
    minimumPaisa,
    maximumPaisa,
    technicianCount: estimates.length,
    distanceMethod: 'straight_line_approximation',
    componentBreakdown: [...componentValues].map(([key, component]) => ({
      key,
      label: component.label,
      minimumPaisa: component.values.reduce(
        (minimum, amount) => Math.min(minimum, amount),
        Number.POSITIVE_INFINITY,
      ),
      maximumPaisa: component.values.reduce(
        (maximum, amount) => Math.max(maximum, amount),
        0,
      ),
    })),
  };
  await db.collection('pricing_quotes').doc(quoteId).set({
    customerId: uid,
    category,
    serviceId,
    latitude,
    longitude,
    minimumPaisa: quote.minimumPaisa,
    maximumPaisa: quote.maximumPaisa,
    currency: 'NPR',
    status: 'available',
    createdAt: fieldValue.serverTimestamp(),
    expiresAt: new Date(Date.now() + 24 * 60 * 60 * 1000),
  });
  return { ...quote, quoteId };
}

function eligibleDistance(request, technician, requiredServiceId) {
  if (
    !isApprovedTechnician(technician) ||
    technician.isAvailable !== true ||
    !technicianProvidesService(technician, requiredServiceId) ||
    (technician.activeEmergencyRequestId != null &&
      technician.activeEmergencyRequestId !== '')
  ) {
    return null;
  }

  const { latitude, longitude, serviceRadiusKm } = technician;
  if (
    !isValidCoordinate(latitude, longitude) ||
    typeof serviceRadiusKm !== 'number' ||
    !Number.isFinite(serviceRadiusKm) ||
    serviceRadiusKm <= 0
  ) {
    return null;
  }

  const distance = distanceKm(
    request.latitude,
    request.longitude,
    latitude,
    longitude,
  );
  return distance <= serviceRadiusKm ? distance : null;
}

function rankedEligibleTechnicians(request, technicianDocs, requiredServiceId) {
  const declinedTechnicians = new Set(
    Array.isArray(request.declinedTechnicianIds)
      ? request.declinedTechnicianIds
      : [],
  );
  return technicianDocs
    .map((document) => {
      if (declinedTechnicians.has(document.id)) return null;
      const technician = document.data();
      const distance = eligibleDistance(request, technician, requiredServiceId);
      return distance == null
        ? null
        : { id: document.id, distance };
    })
    .filter((candidate) => candidate != null)
    .sort(
      (left, right) =>
        left.distance - right.distance || left.id.localeCompare(right.id),
    );
}

function quoteMatchesRequest(quote, request, serviceId, requestId) {
  const expiresAt =
    quote?.expiresAt != null && typeof quote.expiresAt.toDate === 'function'
      ? quote.expiresAt.toDate()
      : quote?.expiresAt;
  return (
    quote?.customerId === request.customerId &&
    quote?.category === request.category &&
    quote?.serviceId === serviceId &&
    quote?.latitude === request.latitude &&
    quote?.longitude === request.longitude &&
    (quote?.status === 'available' ||
      (quote?.status === 'consumed' && quote.requestId === requestId)) &&
    Number.isSafeInteger(quote.minimumPaisa) &&
    Number.isSafeInteger(quote.maximumPaisa) &&
    quote.minimumPaisa >= 0 &&
    quote.maximumPaisa >= quote.minimumPaisa &&
    expiresAt instanceof Date &&
    Number.isFinite(expiresAt.getTime()) &&
    expiresAt.getTime() > Date.now()
  );
}

async function setPendingDispatchState(db, fieldValue, requestRef, status) {
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const request = requestSnapshot.data();
    if (
      !requestSnapshot.exists ||
      request == null ||
      request.status !== 'pending' ||
      request.assignedTechnicianId != null
    ) {
      return { status: request?.status ?? 'not_found' };
    }

    transaction.update(requestRef, {
      dispatchStatus: status,
      dispatchAttemptedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { status };
  });
}
export async function dispatchEmergencyRequest({
  db,
  fieldValue,
  requestId,
  messaging,
}) {
  const requestRef = db.collection('emergency_requests').doc(requestId);
  const requestSnapshot = await requestRef.get();
  if (!requestSnapshot.exists) return { status: 'not_found' };

  const request = requestSnapshot.data();
  if (request.status !== 'pending' || request.assignedTechnicianId != null) {
    return { status: request.status ?? 'not_dispatchable' };
  }

  if (!hasValidDispatchRequest(request)) {
    return setPendingDispatchState(db, fieldValue, requestRef, 'invalid_request');
  }

  const requiredServiceId = serviceIdForEmergencyCategory(request.category);
  if (requiredServiceId == null) {
    return setPendingDispatchState(
      db,
      fieldValue,
      requestRef,
      'unsupported_category',
    );
  }

  let pricingQuoteRef = null;
  let pricingQuote = null;
  if (request.pricingQuoteId != null) {
    if (
      typeof request.pricingQuoteId !== 'string' ||
      request.pricingQuoteId.trim().length === 0 ||
      request.pricingQuoteId.includes('/')
    ) {
      return setPendingDispatchState(
        db,
        fieldValue,
        requestRef,
        'invalid_pricing_quote',
      );
    }
    pricingQuoteRef = db
      .collection('pricing_quotes')
      .doc(request.pricingQuoteId);
    const pricingQuoteSnapshot = await pricingQuoteRef.get();
    pricingQuote = pricingQuoteSnapshot.data();
    if (
      !pricingQuoteSnapshot.exists ||
      !quoteMatchesRequest(
        pricingQuote,
        request,
        requiredServiceId,
        requestId,
      )
    ) {
      return setPendingDispatchState(
        db,
        fieldValue,
        requestRef,
        'invalid_pricing_quote',
      );
    }
  }

  const technicianSnapshot = await db
    .collection('technicians')
    .where('serviceIds', 'array-contains', requiredServiceId)
    .get();
  let technicianDocs = technicianSnapshot.docs;
  let candidates = rankedEligibleTechnicians(
    request,
    technicianDocs,
    requiredServiceId,
  );

  // Older profiles may store display labels (for example "Pipe Repair") in
  // serviceIds. Firestore's exact array-contains query cannot find those, so
  // check legacy values only when no canonical candidate is currently eligible.
  if (candidates.length === 0) {
    const allTechnicians = await db.collection('technicians').get();
    technicianDocs = allTechnicians.docs;
    candidates = rankedEligibleTechnicians(
      request,
      technicianDocs,
      requiredServiceId,
    );
  }

  for (const candidate of candidates) {
    const technicianRef = db.collection('technicians').doc(candidate.id);
    const result = await db.runTransaction(async (transaction) => {
      const currentRequestSnapshot = await transaction.get(requestRef);
      const currentRequest = currentRequestSnapshot.data();
      if (!currentRequestSnapshot.exists || currentRequest == null) {
        return { status: 'not_found' };
      }
      if (
        currentRequest.status !== 'pending' ||
        currentRequest.assignedTechnicianId != null
      ) {
        return { status: currentRequest.status ?? 'not_dispatchable' };
      }
      if (
        !hasValidDispatchRequest(currentRequest) ||
        serviceIdForEmergencyCategory(currentRequest.category) !==
          requiredServiceId
      ) {
        return { status: 'not_dispatchable' };
      }

      const technicianSnapshot = await transaction.get(technicianRef);
      if (!technicianSnapshot.exists) return { status: 'skip_candidate' };
      const technician = technicianSnapshot.data();
      const distance = eligibleDistance(
        currentRequest,
        technician,
        requiredServiceId,
      );
      if (distance == null) {
        return { status: 'skip_candidate' };
      }

      const currentQuoteSnapshot =
        pricingQuoteRef == null
          ? null
          : await transaction.get(pricingQuoteRef);
      const currentQuote = currentQuoteSnapshot?.data();
      if (
        pricingQuoteRef != null &&
        (!currentQuoteSnapshot?.exists ||
          !quoteMatchesRequest(
            currentQuote,
            currentRequest,
            requiredServiceId,
            requestId,
          ))
      ) {
        return { status: 'invalid_pricing_quote' };
      }

      const pricingRulesSnapshot = await transaction.get(
        db.collection('pricing_rules').doc('default'),
      );
      const pricingRules = pricingRulesSnapshot.exists
        ? activePricingRules(pricingRulesSnapshot.data())
        : {};
      const serverTime = fieldValue.serverTimestamp();
      const pricingSnapshot = calculatePricingSnapshot({
        technician,
        serviceId: requiredServiceId,
        rules: pricingRules,
        distanceKm: distance,
        urgencyLevel: 'emergency',
        scheduledAt: new Date(),
      });
      const acceptedQuote = currentQuote ?? pricingQuote;
      if (acceptedQuote != null && pricingSnapshot == null) {
        return { status: 'skip_candidate' };
      }
      if (
        acceptedQuote != null &&
        acceptedQuote.status === 'available'
      ) {
        transaction.update(pricingQuoteRef, {
          status: 'consumed',
          requestId,
          consumedAt: serverTime,
        });
      }
      if (
        acceptedQuote != null &&
        (pricingSnapshot.totalPaisa < acceptedQuote.minimumPaisa ||
          pricingSnapshot.totalPaisa > acceptedQuote.maximumPaisa)
      ) {
        transaction.update(requestRef, {
          status: 'pending_price_confirmation',
          dispatchStatus: 'price_confirmation_required',
          pendingPriceTechnicianId: candidate.id,
          pendingPricingSnapshot: pricingSnapshot,
          pendingPricingQuoteRangePaisa: {
            minimumPaisa: acceptedQuote.minimumPaisa,
            maximumPaisa: acceptedQuote.maximumPaisa,
          },
          updatedAt: serverTime,
        });
        return {
          status: 'price_confirmation_required',
          technicianId: candidate.id,
        };
      }
      transaction.update(requestRef, {
        assignedTechnicianId: candidate.id,
        assignedAt: serverTime,
        status: 'assigned',
        dispatchStatus: 'assigned',
        dispatchAttemptedAt: serverTime,
        estimatedEtaMinutes: null,
        estimatedCostNpr: pricingSnapshot?.totalNpr ?? null,
        estimatedCostPaisa: pricingSnapshot?.totalPaisa ?? null,
        estimatedCostBasis: pricingSnapshot?.basis ?? null,
        pricingSnapshot,
        customerAcceptedPricingQuote:
          acceptedQuote == null
            ? null
            : {
                quoteId: request.pricingQuoteId,
                minimumPaisa: acceptedQuote.minimumPaisa,
                maximumPaisa: acceptedQuote.maximumPaisa,
                currency: 'NPR',
              },
        updatedAt: serverTime,
      });
      transaction.update(technicianRef, {
        activeEmergencyRequestId: requestId,
        updatedAt: serverTime,
      });
      return { status: 'assigned', technicianId: candidate.id };
    });

    if (result.status !== 'skip_candidate') {
      if (result.status === 'assigned' && messaging) {
        await sendUserNotification({
          db,
          messaging,
          fieldValue,
          recipientUid: result.technicianId,
          title: 'New Emergency Request',
          body: 'A new emergency request is available for your service.',
          eventType: 'emergency_assigned',
          emergencyRequestId: requestId,
        }).catch((error) =>
          console.error('Notification delivery failed.', error?.code),
        );
      }
      if (result.status === 'price_confirmation_required' && messaging) {
        await sendUserNotification({
          db,
          messaging,
          fieldValue,
          recipientUid: request.customerId,
          title: 'Emergency estimate needs approval',
          body: 'Review the updated price in your emergency request to continue.',
          eventType: 'emergency_price_confirmation_required',
          emergencyRequestId: requestId,
        }).catch((error) =>
          console.error('Notification delivery failed.', error?.code),
        );
      }
      return result;
    }
  }

  return setPendingDispatchState(
    db,
    fieldValue,
    requestRef,
    'no_eligible_technician',
  );
}

export async function respondToEmergencyPriceConfirmation({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
  decision,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (
    typeof requestId !== 'string' ||
    requestId.trim().length === 0 ||
    requestId.includes('/')
  ) {
    throw new DispatchError(
      'invalid-argument',
      'A valid emergency request ID is required.',
    );
  }
  if (!['accept', 'decline'].includes(decision)) {
    throw new DispatchError(
      'invalid-argument',
      'Choose whether to accept or decline the updated estimate.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const result = await db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const request = requestSnapshot.data();
    if (!requestSnapshot.exists || request == null) {
      throw new DispatchError('not-found', 'Emergency request was not found.');
    }
    if (request.customerId !== uid) {
      throw new DispatchError(
        'permission-denied',
        'Only the requesting customer may decide on the updated estimate.',
      );
    }
    if (request.status !== 'pending_price_confirmation') {
      throw new DispatchError(
        'failed-precondition',
        'There is no pending price change for this request.',
      );
    }

    const technicianId = request.pendingPriceTechnicianId;
    const technicianRef =
      typeof technicianId === 'string' && technicianId.trim().length > 0
        ? db.collection('technicians').doc(technicianId)
        : null;
    if (technicianRef == null) {
      throw new DispatchError(
        'failed-precondition',
        'The proposed technician is no longer available.',
      );
    }

    if (decision === 'decline') {
      transaction.update(requestRef, {
        status: 'pending',
        dispatchStatus: 'customer_declined_price',
        declinedTechnicianIds: [
          ...new Set([
            ...(Array.isArray(request.declinedTechnicianIds)
              ? request.declinedTechnicianIds
              : []),
            technicianId,
          ]),
        ],
        pendingPriceTechnicianId: null,
        pendingPricingSnapshot: null,
        pendingPricingQuoteRangePaisa: null,
        updatedAt: fieldValue.serverTimestamp(),
      });
      return { status: 'declined' };
    }

    const [technicianSnapshot, pricingRulesSnapshot, quoteSnapshot] =
      await Promise.all([
        transaction.get(technicianRef),
        transaction.get(db.collection('pricing_rules').doc('default')),
        request.pricingQuoteId == null
          ? Promise.resolve(null)
          : transaction.get(
              db.collection('pricing_quotes').doc(request.pricingQuoteId),
            ),
      ]);
    const technician = technicianSnapshot.data();
    const serviceId = serviceIdForEmergencyCategory(request.category);
    const quote = quoteSnapshot?.data();
    const expectedSnapshot = request.pendingPricingSnapshot;
    const distance =
      serviceId == null || !technicianSnapshot.exists
        ? null
        : eligibleDistance(request, technician, serviceId);
    if (
      distance == null ||
      serviceId == null ||
      !quoteSnapshot?.exists ||
      !quoteMatchesRequest(quote, request, serviceId, requestId) ||
      expectedSnapshot == null
    ) {
      throw new DispatchError(
        'failed-precondition',
        'The proposed technician or pricing quote is no longer valid. Retry dispatch.',
      );
    }

    const pricingRules = pricingRulesSnapshot.exists
      ? activePricingRules(pricingRulesSnapshot.data())
      : {};
    const pricingSnapshot = calculatePricingSnapshot({
      technician,
      serviceId,
      rules: pricingRules,
      distanceKm: distance,
      urgencyLevel: 'emergency',
      scheduledAt: new Date(),
    });
    if (pricingSnapshot == null) {
      throw new DispatchError(
        'failed-precondition',
        'The current service estimate is unavailable. Retry dispatch.',
      );
    }
    if (pricingSnapshot.totalPaisa !== expectedSnapshot.totalPaisa) {
      transaction.update(requestRef, {
        pendingPricingSnapshot: pricingSnapshot,
        updatedAt: fieldValue.serverTimestamp(),
      });
      return { status: 'price_changed', pricingSnapshot };
    }

    const serverTime = fieldValue.serverTimestamp();
    transaction.update(requestRef, {
      assignedTechnicianId: technicianId,
      assignedAt: serverTime,
      status: 'assigned',
      dispatchStatus: 'assigned',
      dispatchAttemptedAt: serverTime,
      estimatedCostNpr: pricingSnapshot.totalNpr,
      estimatedCostPaisa: pricingSnapshot.totalPaisa,
      estimatedCostBasis: pricingSnapshot.basis,
      pricingSnapshot,
      customerAcceptedPricingQuote: {
        quoteId: request.pricingQuoteId,
        minimumPaisa: quote.minimumPaisa,
        maximumPaisa: quote.maximumPaisa,
        currency: 'NPR',
      },
      pendingPriceTechnicianId: null,
      pendingPricingSnapshot: null,
      pendingPricingQuoteRangePaisa: null,
      updatedAt: serverTime,
    });
    transaction.update(technicianRef, {
      activeEmergencyRequestId: requestId,
      updatedAt: serverTime,
    });
    return { status: 'assigned', technicianId, pricingSnapshot };
  });

  if (result.status === 'declined') {
    const dispatch = await requestEmergencyDispatch({
      db,
      fieldValue,
      messaging,
      uid,
      requestId,
    });
    return { status: 'declined', dispatchStatus: dispatch.status };
  }
  if (result.status === 'assigned' && messaging) {
    await sendUserNotification({
      db,
      messaging,
      fieldValue,
      recipientUid: result.technicianId,
      title: 'New Emergency Request',
      body: 'A new emergency request is available for your service.',
      eventType: 'emergency_assigned',
      emergencyRequestId: requestId,
    }).catch((error) =>
      console.error('Notification delivery failed.', error?.code),
    );
  }
  return { status: result.status };
}

export async function requestEmergencyDispatch({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const requestSnapshot = await requestRef.get();
  if (!requestSnapshot.exists) {
    throw new DispatchError('not-found', 'Emergency request was not found.');
  }
  const request = requestSnapshot.data();
  if (request.customerId !== uid) {
    throw new DispatchError(
      'permission-denied',
      'Only the request owner may retry dispatch.',
    );
  }
  if (request.status !== 'pending') {
    throw new DispatchError(
      'failed-precondition',
      'Only pending emergency requests can be dispatched.',
    );
  }

  return dispatchEmergencyRequest({ db, fieldValue, requestId, messaging });
}

export async function updateEmergencyJobStatus({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
  status,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }

  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }
  if (typeof status !== 'string') {
    throw new DispatchError('invalid-argument', 'A valid status is required.');
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const technicianRef = db.collection('technicians').doc(uid);
  const paymentRef = db.collection('payments').doc(`emergency_${requestId}`);
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!requestSnapshot.exists || !technicianSnapshot.exists) {
      throw new DispatchError(
        'not-found',
        'Emergency assignment was not found.',
      );
    }

    const request = requestSnapshot.data();
    const technician = technicianSnapshot.data();
    const canRestoreMissingAssignmentLock =
      status === 'accepted' &&
      (technician.activeEmergencyRequestId == null ||
        technician.activeEmergencyRequestId === '');
    if (
      request.assignedTechnicianId !== uid ||
      !isApprovedTechnician(technician) ||
      (technician.activeEmergencyRequestId !== requestId &&
        !canRestoreMissingAssignmentLock)
    ) {
      throw new DispatchError(
        'permission-denied',
        'Only the assigned approved technician may update this emergency.',
      );
    }
    if (!STATUS_TRANSITIONS.get(request.status)?.has(status)) {
      throw new DispatchError(
        'failed-precondition',
        'The emergency status transition is not allowed.',
      );
    }

    if (status === 'completed') {
      await createPendingCompletionPayment({
        db,
        fieldValue,
        transaction,
        paymentRef,
        jobId: requestId,
        jobType: 'emergency',
        technicianId: uid,
        serviceTitle: request.category || 'Emergency service',
        baseAmount: request.estimatedCostNpr,
        baseAmountPaisa: request.estimatedCostPaisa,
      });
    }

    const serverTime = fieldValue.serverTimestamp();
    transaction.update(requestRef, {
      status,
      updatedAt: serverTime,
    });
    if (canRestoreMissingAssignmentLock) {
      transaction.update(technicianRef, {
        activeEmergencyRequestId: requestId,
        updatedAt: serverTime,
      });
    }
    if (status === 'completed') {
      transaction.update(technicianRef, {
        activeEmergencyRequestId: null,
        updatedAt: serverTime,
      });
      transaction.delete(
        requestRef.collection('tracking').doc('latest'),
      );
    }
    return { status, customerId: request.customerId };
  }).then(async (result) => {
    if (messaging) {
      const notifications = {
        accepted: ['Technician Assigned', 'A technician has accepted your emergency request.', 'emergency_accepted'],
        en_route: ['Technician on the Way', 'Your technician is travelling to your location.', 'technician_en_route'],
        arrived: ['Technician Arrived', 'Your technician has arrived.', 'technician_arrived'],
        completed: ['Service Completed', 'Your emergency service has been completed.', 'emergency_completed'],
      };
      const notification = notifications[result.status];
      if (notification) {
        await sendUserNotification({
          db,
          messaging,
          fieldValue,
          recipientUid: result.customerId,
          title: notification[0],
          body: notification[1],
          eventType: notification[2],
          emergencyRequestId: requestId,
        }).catch((error) =>
          console.error('Notification delivery failed.', error?.code),
        );
      }
    }
    return { status: result.status };
  });
}

export async function declineEmergencyAssignment({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const technicianRef = db.collection('technicians').doc(uid);
  const result = await db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!requestSnapshot.exists || !technicianSnapshot.exists) {
      throw new DispatchError('not-found', 'Emergency assignment was not found.');
    }
    const request = requestSnapshot.data();
    const technician = technicianSnapshot.data();
    if (
      Array.isArray(request.declinedTechnicianIds) &&
      request.declinedTechnicianIds.includes(uid) &&
      request.assignedTechnicianId !== uid
    ) {
      return { alreadyDeclined: true, customerId: request.customerId };
    }
    if (
      request.status !== 'assigned' ||
      request.assignedTechnicianId !== uid ||
      technician.activeEmergencyRequestId !== requestId ||
      !isApprovedTechnician(technician)
    ) {
      throw new DispatchError(
        'permission-denied',
        'Only the assigned technician may decline this emergency request.',
      );
    }

    transaction.update(requestRef, {
      status: 'pending',
      dispatchStatus: 'redispatching',
      assignedTechnicianId: null,
      assignedAt: null,
      estimatedEtaMinutes: null,
      estimatedCostNpr: null,
      estimatedCostPaisa: null,
      estimatedCostBasis: null,
      pricingSnapshot: null,
      declinedTechnicianIds: [
        ...new Set([
          ...(Array.isArray(request.declinedTechnicianIds)
            ? request.declinedTechnicianIds
            : []),
          uid,
        ]),
      ],
      dispatchAttemptedAt: fieldValue.serverTimestamp(),
      updatedAt: fieldValue.serverTimestamp(),
    });
    transaction.update(technicianRef, {
      activeEmergencyRequestId: null,
      updatedAt: fieldValue.serverTimestamp(),
    });
    return { customerId: request.customerId };
  });
  if (result.alreadyDeclined) {
    const current = await requestRef.get();
    return { status: current.data()?.status ?? 'pending', alreadyDeclined: true };
  }

  const dispatchResult = await dispatchEmergencyRequest({
    db,
    fieldValue,
    requestId,
    messaging,
  });
  await sendUserNotification({
    db,
    messaging,
    fieldValue,
    recipientUid: result.customerId,
    title: 'Technician unavailable',
    body:
      dispatchResult.status === 'assigned'
        ? 'We are finding another available technician for your emergency request.'
        : 'The technician could not take your request. We are still looking for an available technician.',
    eventType: 'emergency_technician_declined',
    emergencyRequestId: requestId,
  }).catch((error) =>
    console.error('Emergency decline notification failed.', error?.code),
  );
  return dispatchResult;
}

export async function updateEmergencyTechnicianLocation({
  db,
  fieldValue,
  uid,
  requestId,
  latitude,
  longitude,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }
  if (!isValidCoordinate(latitude, longitude)) {
    throw new DispatchError(
      'invalid-argument',
      'A valid GPS coordinate is required.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const technicianRef = db.collection('technicians').doc(uid);
  const locationRef = requestRef.collection('tracking').doc('latest');
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!requestSnapshot.exists || !technicianSnapshot.exists) {
      throw new DispatchError(
        'not-found',
        'Emergency assignment was not found.',
      );
    }

    const request = requestSnapshot.data();
    const technician = technicianSnapshot.data();
    if (
      request.assignedTechnicianId !== uid ||
      !isApprovedTechnician(technician) ||
      technician.activeEmergencyRequestId !== requestId
    ) {
      throw new DispatchError(
        'permission-denied',
        'Only the assigned approved technician may share this location.',
      );
    }
    if (!LOCATION_SHARING_STATUSES.has(request.status)) {
      throw new DispatchError(
        'failed-precondition',
        'Accept the emergency before sharing live location.',
      );
    }

    transaction.set(locationRef, {
      requestId,
      technicianId: uid,
      latitude,
      longitude,
      updatedAt: fieldValue.serverTimestamp(),
      expiresAt: new Date(Date.now() + LOCATION_EXPIRY_MILLISECONDS),
    });
    return { updated: true };
  });
}

export async function cancelEmergencyRequest({
  db,
  fieldValue,
  messaging,
  uid,
  requestId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    if (!requestSnapshot.exists) {
      throw new DispatchError('not-found', 'Emergency request was not found.');
    }
    const request = requestSnapshot.data();
    if (request.customerId !== uid) {
      throw new DispatchError(
        'permission-denied',
        'Only the emergency customer may cancel this request.',
      );
    }
    if (request.status === 'completed' || request.status === 'cancelled') {
      throw new DispatchError(
        'failed-precondition',
        'This emergency request cannot be cancelled.',
      );
    }

    const serverTime = fieldValue.serverTimestamp();
    transaction.update(requestRef, {
      status: 'cancelled',
      cancelledAt: serverTime,
      cancelledBy: uid,
      updatedAt: serverTime,
    });

    const technicianId = request.assignedTechnicianId;
    if (typeof technicianId === 'string' && technicianId.length > 0) {
      const technicianRef = db.collection('technicians').doc(technicianId);
      transaction.update(technicianRef, {
        activeEmergencyRequestId: null,
        updatedAt: serverTime,
      });
    }
    transaction.delete(
      requestRef.collection('tracking').doc('latest'),
    );

    return {
      status: 'cancelled',
      technicianId:
        typeof technicianId === 'string' ? technicianId : null,
    };
  }).then(async (result) => {
    if (messaging && result.technicianId) {
      await sendUserNotification({
        db,
        messaging,
        fieldValue,
        recipientUid: result.technicianId,
        title: 'Emergency Cancelled',
        body: 'The customer cancelled the assigned emergency.',
        eventType: 'emergency_cancelled',
        emergencyRequestId: requestId,
      }).catch((error) =>
        console.error('Notification delivery failed.', error?.code),
      );
    }
    return { status: result.status };
  });
}

export async function stopEmergencyTechnicianLocationSharing({
  db,
  uid,
  requestId,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new DispatchError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new DispatchError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const technicianRef = db.collection('technicians').doc(uid);
  const locationRef = requestRef.collection('tracking').doc('latest');
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!requestSnapshot.exists || !technicianSnapshot.exists) {
      throw new DispatchError(
        'not-found',
        'Emergency assignment was not found.',
      );
    }

    const request = requestSnapshot.data();
    const technician = technicianSnapshot.data();
    if (
      request.assignedTechnicianId !== uid ||
      !isApprovedTechnician(technician) ||
      technician.activeEmergencyRequestId !== requestId
    ) {
      throw new DispatchError(
        'permission-denied',
        'Only the assigned approved technician may stop location sharing.',
      );
    }
    if (!LOCATION_SHARING_STATUSES.has(request.status)) {
      throw new DispatchError(
        'failed-precondition',
        'Location sharing is not active for this emergency.',
      );
    }

    transaction.delete(locationRef);
    return { stopped: true };
  });
}

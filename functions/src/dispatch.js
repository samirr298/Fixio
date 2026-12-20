const SERVICE_ID_BY_CATEGORY = new Map([
  ['burst pipe / flooding', 'plumbing'],
  ['plumbing & flooding', 'plumbing'],
  ['plumbing burst', 'plumbing'],
  ['electrical spark / blackout', 'electrical'],
  ['electrical & power outage', 'electrical'],
  ['electrical hazard', 'electrical'],
]);

const STATUS_TRANSITIONS = new Map([
  ['assigned', new Set(['accepted'])],
  ['accepted', new Set(['en_route'])],
  ['en_route', new Set(['arrived'])],
  ['arrived', new Set(['completed'])],
]);
const LOCATION_SHARING_STATUSES = new Set(['accepted', 'en_route', 'arrived']);
const LOCATION_EXPIRY_MILLISECONDS = 2 * 60 * 1000;

export class DispatchError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'DispatchError';
    this.code = code;
  }
}

export function serviceIdForEmergencyCategory(category) {
  if (typeof category !== 'string') return null;
  return SERVICE_ID_BY_CATEGORY.get(category.trim().toLowerCase()) ?? null;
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

function eligibleDistance(request, technician, requiredServiceId) {
  if (
    technician.verificationStatus !== 'approved' ||
    technician.isAvailable !== true ||
    !Array.isArray(technician.serviceIds) ||
    !technician.serviceIds.includes(requiredServiceId) ||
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
  return technicianDocs
    .map((document) => {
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

  const technicianSnapshot = await db
    .collection('technicians')
    .where('serviceIds', 'array-contains', requiredServiceId)
    .get();
  const candidates = rankedEligibleTechnicians(
    request,
    technicianSnapshot.docs,
    requiredServiceId,
  );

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
      if (
        eligibleDistance(currentRequest, technician, requiredServiceId) == null
      ) {
        return { status: 'skip_candidate' };
      }

      const serverTime = fieldValue.serverTimestamp();
      transaction.update(requestRef, {
        assignedTechnicianId: candidate.id,
        assignedAt: serverTime,
        status: 'assigned',
        dispatchStatus: 'assigned',
        dispatchAttemptedAt: serverTime,
        estimatedEtaMinutes: null,
        estimatedCostNpr: null,
        updatedAt: serverTime,
      });
      transaction.update(technicianRef, {
        activeEmergencyRequestId: requestId,
        isAvailable: false,
        updatedAt: serverTime,
      });
      return { status: 'assigned', technicianId: candidate.id };
    });

    if (result.status !== 'skip_candidate') return result;
  }

  return setPendingDispatchState(
    db,
    fieldValue,
    requestRef,
    'no_eligible_technician',
  );
}

export async function requestEmergencyDispatch({
  db,
  fieldValue,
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

  return dispatchEmergencyRequest({ db, fieldValue, requestId });
}

export async function updateEmergencyJobStatus({
  db,
  fieldValue,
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
      technician.verificationStatus !== 'approved' ||
      technician.activeEmergencyRequestId !== requestId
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

    const serverTime = fieldValue.serverTimestamp();
    transaction.update(requestRef, {
      status,
      updatedAt: serverTime,
    });
    if (status === 'completed') {
      transaction.update(technicianRef, {
        activeEmergencyRequestId: null,
        updatedAt: serverTime,
      });
      transaction.delete(
        requestRef.collection('tracking').doc('latest'),
      );
    }
    return { status };
  });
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
      technician.verificationStatus !== 'approved' ||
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
      technician.verificationStatus !== 'approved' ||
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

export async function cleanupEmergencyLocationOnUpdate({
  db,
  fieldValue,
  requestId,
  previousTechnicianId,
}) {
  const requestRef = db.collection('emergency_requests').doc(requestId);
  const locationRef = requestRef.collection('tracking').doc('latest');
  const previousTechnicianRef =
    typeof previousTechnicianId === 'string' &&
    previousTechnicianId.trim().length > 0
      ? db.collection('technicians').doc(previousTechnicianId)
      : null;

  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const technicianSnapshot = previousTechnicianRef == null
      ? null
      : await transaction.get(previousTechnicianRef);
    if (!requestSnapshot.exists) return false;

    const request = requestSnapshot.data();
    const terminal = ['completed', 'cancelled'].includes(request.status);
    const assignmentChanged =
      previousTechnicianId != null &&
      request.assignedTechnicianId !== previousTechnicianId;
    if (!terminal && !assignmentChanged) return false;

    transaction.delete(locationRef);
    const technician = technicianSnapshot?.data();
    if (technician?.activeEmergencyRequestId === requestId) {
      transaction.update(previousTechnicianRef, {
        activeEmergencyRequestId: null,
        updatedAt: fieldValue.serverTimestamp(),
      });
    }
    return true;
  });
}

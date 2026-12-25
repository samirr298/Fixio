import { FieldPath } from 'firebase-admin/firestore';

import { distanceKm, isValidCoordinate } from './dispatch_service.js';

const VALID_SERVICE_IDS = new Set([
  'plumbing',
  'electrical',
  'heating_ac',
  'appliances',
  'carpentry',
  'painting',
]);
const MAX_TECHNICIAN_IDS = 20;
const MAX_DISCOVERY_PAGE_SIZE = 20;
const DISCOVERY_SCAN_BATCH_SIZE = 20;
const MAX_DISCOVERY_SCAN_SIZE = 100;
const MAX_PUBLIC_NAME_LENGTH = 120;
const MAX_PUBLIC_WORK_TYPE_LENGTH = 80;
const CONTACTABLE_EMERGENCY_STATUSES = new Set([
  'assigned',
  'accepted',
  'en_route',
  'arrived',
]);

export class TechnicianProfileError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'TechnicianProfileError';
    this.code = code;
  }
}

function requireAuthenticatedUid(uid) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new TechnicianProfileError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
}

function validDocumentId(id) {
  return (
    typeof id === 'string' &&
    id.trim().length > 0 &&
    id === id.trim() &&
    id.trim().length <= 128 &&
    !id.includes('/')
  );
}

function optionalNumber(value) {
  return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

function publicTechnicianProfile(document) {
  const data = document.data();
  const serviceIds = Array.isArray(data.serviceIds)
    ? [...new Set(
        data.serviceIds.filter(
          (serviceId) =>
            typeof serviceId === 'string' &&
            VALID_SERVICE_IDS.has(serviceId),
        ),
      )]
    : [];
  return {
    technicianId: document.id,
    name:
      typeof data.name === 'string' &&
      data.name.length <= MAX_PUBLIC_NAME_LENGTH
        ? data.name
        : '',
    serviceIds,
    workType:
      typeof data.workType === 'string' &&
      data.workType.length <= MAX_PUBLIC_WORK_TYPE_LENGTH
        ? data.workType
        : null,
    verificationStatus:
      data.verificationStatus === 'approved' || data.isVerified === true
        ? 'approved'
        : (typeof data.verificationStatus === 'string'
            ? data.verificationStatus
            : 'pending'),
    isAvailable: data.isAvailable === true,
    rating: optionalNumber(data.rating),
    reviewCount:
      Number.isInteger(data.reviewCount) && data.reviewCount >= 0
        ? data.reviewCount
        : null,
    experienceYears:
      Number.isInteger(data.experienceYears) && data.experienceYears >= 0
        ? data.experienceYears
        : null,
    completedJobs:
      Number.isInteger(data.completedJobs) && data.completedJobs >= 0
        ? data.completedJobs
        : null,
  };
}

function recommendationScore(technician, distance) {
  const rating = optionalNumber(technician.rating) ?? 0;
  const experience = Number.isInteger(technician.experienceYears)
    ? technician.experienceYears
    : 0;
  const completedJobs = Number.isInteger(technician.completedJobs)
    ? technician.completedJobs
    : 0;
  const ratingScore = (Math.min(5, Math.max(0, rating)) / 5) * 100;
  const distanceScore =
    distance <= 0
      ? 100
      : Math.min(100, Math.max(0, (1 - distance / 20) * 100));
  const experienceScore = Math.min(
    100,
    Math.max(0, (experience / 10) * 100),
  );
  const completedJobsScore = Math.min(
    100,
    Math.max(0, (completedJobs / 100) * 100),
  );
  return (
    ratingScore * 0.4 +
    distanceScore * 0.35 +
    experienceScore * 0.15 +
    completedJobsScore * 0.1
  );
}

function eligibleDistance(customer, technician, serviceId) {
  if (
    (technician.verificationStatus !== 'approved' &&
      technician.isVerified !== true) ||
    technician.isAvailable !== true ||
    !Array.isArray(technician.serviceIds) ||
    !technician.serviceIds.includes(serviceId) ||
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
    customer.latitude,
    customer.longitude,
    latitude,
    longitude,
  );
  return distance <= serviceRadiusKm ? distance : null;
}

function validateDiscoveryArguments({
  serviceId,
  technicianIds,
  latitude,
  longitude,
  pageSize,
  cursor,
}) {
  if (
    serviceId != null &&
    (typeof serviceId !== 'string' || !VALID_SERVICE_IDS.has(serviceId))
  ) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'A supported service ID is required.',
    );
  }

  if (technicianIds != null) {
    if (
      !Array.isArray(technicianIds) ||
      technicianIds.length > MAX_TECHNICIAN_IDS ||
      new Set(technicianIds).size !== technicianIds.length ||
      technicianIds.some((id) => !validDocumentId(id))
    ) {
      throw new TechnicianProfileError(
        'invalid-argument',
        `Technician IDs must be a list of up to ${MAX_TECHNICIAN_IDS} valid IDs.`,
      );
    }
    if (
      serviceId != null ||
      latitude != null ||
      longitude != null ||
      cursor != null
    ) {
      throw new TechnicianProfileError(
        'invalid-argument',
        'Technician IDs cannot be combined with discovery filters or a cursor.',
      );
    }
  }

  if (
    pageSize != null &&
    (!Number.isInteger(pageSize) ||
      pageSize < 1 ||
      pageSize > MAX_DISCOVERY_PAGE_SIZE)
  ) {
    throw new TechnicianProfileError(
      'invalid-argument',
      `Page size must be an integer from 1 to ${MAX_DISCOVERY_PAGE_SIZE}.`,
    );
  }
  if (cursor != null && !validDocumentId(cursor)) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'The discovery cursor is invalid.',
    );
  }

  const hasLatitude = latitude != null;
  const hasLongitude = longitude != null;
  if (hasLatitude !== hasLongitude) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'Both customer coordinates are required for nearby recommendations.',
    );
  }
  if (
    hasLatitude &&
    (!isValidCoordinate(latitude, longitude) || serviceId == null)
  ) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'Valid coordinates and a service ID are required for nearby recommendations.',
    );
  }
}

async function loadTechnicianDocuments(db, technicianIds) {
  const collection = db.collection('technicians');
  const snapshots = await Promise.all(
    technicianIds.map((id) => collection.doc(id).get()),
  );
  return snapshots.filter((snapshot) => snapshot.exists);
}

export async function discoverTechnicians({
  db,
  uid,
  serviceId,
  technicianIds,
  latitude,
  longitude,
  pageSize,
  cursor,
}) {
  requireAuthenticatedUid(uid);
  const resolvedPageSize = pageSize ?? MAX_DISCOVERY_PAGE_SIZE;
  validateDiscoveryArguments({
    serviceId,
    technicianIds,
    latitude,
    longitude,
    pageSize,
    cursor,
  });

  if (technicianIds != null) {
    if (technicianIds.length > resolvedPageSize) {
      throw new TechnicianProfileError(
        'invalid-argument',
        'Page size cannot be smaller than the technician ID list.',
      );
    }
    const documents = await loadTechnicianDocuments(db, technicianIds);
    return {
      technicians: documents
        .filter((document) => document.data().verificationStatus === 'approved')
        .slice(0, resolvedPageSize)
        .map(publicTechnicianProfile),
      nextCursor: null,
      hasMore: false,
    };
  }

  const technicianCollection = db
    .collection('technicians')
    .where('verificationStatus', '==', 'approved')
    .orderBy(FieldPath.documentId());
  const customer =
    latitude == null ? null : { latitude, longitude };
  const page = [];
  let scannedCount = 0;
  let lastScannedId = cursor ?? null;
  let exhausted = false;

  while (
    page.length < resolvedPageSize &&
    scannedCount < MAX_DISCOVERY_SCAN_SIZE
  ) {
    let query = technicianCollection.limit(DISCOVERY_SCAN_BATCH_SIZE);
    if (lastScannedId != null) query = query.startAfter(lastScannedId);
    const snapshot = await query.get();
    if (snapshot.empty) {
      exhausted = true;
      break;
    }

    for (const document of snapshot.docs) {
      lastScannedId = document.id;
      scannedCount += 1;
      const data = document.data();
      if (
        serviceId != null &&
        (!Array.isArray(data.serviceIds) ||
          !data.serviceIds.includes(serviceId))
      ) {
        continue;
      }

      const distance =
        customer == null
          ? null
          : eligibleDistance(customer, data, serviceId);
      if (customer != null && distance == null) continue;
      if (
        customer == null &&
        (data.isAvailable !== true ||
          (data.activeEmergencyRequestId != null &&
            data.activeEmergencyRequestId !== ''))
      ) continue;

      page.push({
        document,
        distance,
        score:
          distance == null ? null : recommendationScore(data, distance),
      });
      if (page.length === resolvedPageSize) break;
    }

    if (page.length === resolvedPageSize) break;
    if (snapshot.size < DISCOVERY_SCAN_BATCH_SIZE) {
      exhausted = true;
      break;
    }
  }

  if (!exhausted && lastScannedId != null) {
    const nextSnapshot = await technicianCollection
      .startAfter(lastScannedId)
      .limit(1)
      .get();
    exhausted = nextSnapshot.empty;
  }

  // Compatibility for technicians migrated before verificationStatus was
  // introduced. Their canonical legacy approval field is isVerified.
  if (page.length === 0 && cursor == null) {
    const legacySnapshot = await db
      .collection('technicians')
      .where('isVerified', '==', true)
      .limit(DISCOVERY_SCAN_BATCH_SIZE)
      .get();

    for (const document of legacySnapshot.docs) {
      const data = document.data();
      if (
        data.verificationStatus === 'approved' ||
        data.isVerified !== true
      ) continue;
      if (
        serviceId != null &&
        (!Array.isArray(data.serviceIds) ||
          !data.serviceIds.includes(serviceId))
      ) continue;
      const distance =
        customer == null
          ? null
          : eligibleDistance(customer, data, serviceId);
      if (customer != null && distance == null) continue;
      if (
        customer == null &&
        (data.isAvailable !== true ||
          (data.activeEmergencyRequestId != null &&
            data.activeEmergencyRequestId !== ''))
      ) continue;
      page.push({
        document,
        distance,
        score:
          distance == null ? null : recommendationScore(data, distance),
      });
      if (page.length === resolvedPageSize) break;
    }
  }

  if (customer != null) {
    page.sort(
      (left, right) =>
        right.score - left.score ||
        left.distance - right.distance ||
        left.document.id.localeCompare(right.document.id),
    );
  } else {
    page.sort((left, right) =>
      left.document.id.localeCompare(right.document.id),
    );
  }

  // This signals remaining approved candidates; later candidates may still
  // be excluded by service, availability, lock, or coverage checks.
  const hasMore = !exhausted;
  return {
    technicians: page.map(({ document, distance }) => {
      const profile = publicTechnicianProfile(document);
      if (distance == null) return profile;
      const data = document.data();
      return {
        ...profile,
        distanceKm: distance,
        latitude: data.latitude,
        longitude: data.longitude,
      };
    }),
    nextCursor: hasMore ? lastScannedId : null,
    hasMore,
  };
}

function requireAssignedTechnicianId(technicianId) {
  if (!validDocumentId(technicianId)) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'An assigned technician ID is required.',
    );
  }
}

async function loadAssignedTechnician({
  db,
  uid,
  technicianId,
  requestCollection,
  requestId,
}) {
  const requestSnapshot = await db
    .collection(requestCollection)
    .doc(requestId)
    .get();
  if (!requestSnapshot.exists) {
    throw new TechnicianProfileError(
      'not-found',
      'The assigned request was not found.',
    );
  }

  const request = requestSnapshot.data();
  if (request.customerId !== uid) {
    throw new TechnicianProfileError(
      'permission-denied',
      'You are not authorized to view this assigned technician.',
    );
  }
  if (request.assignedTechnicianId !== technicianId) {
    throw new TechnicianProfileError(
      'permission-denied',
      'The technician ID does not match this request assignment.',
    );
  }

  const technicianSnapshot = await db
    .collection('technicians')
    .doc(request.assignedTechnicianId)
    .get();
  if (!technicianSnapshot.exists) {
    throw new TechnicianProfileError(
      'not-found',
      'The assigned technician profile was not found.',
    );
  }

  const technician = technicianSnapshot.data();
  if (
    technician.uid != null &&
    technician.uid !== technicianSnapshot.id
  ) {
    throw new TechnicianProfileError(
      'failed-precondition',
      'The assigned technician profile is inconsistent.',
    );
  }
  return { request, technicianSnapshot, technician };
}

export async function getAssignedTechnicianProfile({
  db,
  uid,
  bookingId,
  emergencyRequestId,
  technicianId,
}) {
  requireAuthenticatedUid(uid);
  requireAssignedTechnicianId(technicianId);

  const hasBookingId = bookingId != null;
  const hasEmergencyRequestId = emergencyRequestId != null;
  if (hasBookingId === hasEmergencyRequestId) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'Provide exactly one booking ID or emergency request ID.',
    );
  }
  const requestId = hasBookingId ? bookingId : emergencyRequestId;
  if (!validDocumentId(requestId)) {
    throw new TechnicianProfileError(
      'invalid-argument',
      'A valid request ID is required.',
    );
  }

  const { request, technicianSnapshot, technician } =
    await loadAssignedTechnician({
      db,
      uid,
      technicianId,
      requestCollection: hasBookingId ? 'bookings' : 'emergency_requests',
      requestId,
    });

  const profile = {
    technicianId: technicianSnapshot.id,
    name: typeof technician.name === 'string' ? technician.name : '',
  };

  if (hasBookingId) {
    return {
      technician: {
        ...profile,
        workType:
          typeof technician.workType === 'string' ? technician.workType : null,
        verificationStatus:
          typeof technician.verificationStatus === 'string'
            ? technician.verificationStatus
            : null,
        rating: optionalNumber(technician.rating),
        reviewCount:
          Number.isInteger(technician.reviewCount) && technician.reviewCount >= 0
            ? technician.reviewCount
            : null,
        serviceIds: Array.isArray(technician.serviceIds)
          ? technician.serviceIds.filter((serviceId) =>
              VALID_SERVICE_IDS.has(serviceId),
            )
          : [],
        isAvailable:
          typeof technician.isAvailable === 'boolean'
            ? technician.isAvailable
            : null,
        experienceYears:
          Number.isInteger(technician.experienceYears) &&
          technician.experienceYears >= 0
            ? technician.experienceYears
            : null,
        completedJobs:
          Number.isInteger(technician.completedJobs) &&
          technician.completedJobs >= 0
            ? technician.completedJobs
            : null,
        phone:
          technician.verificationStatus === 'approved' &&
          typeof technician.phone === 'string' && technician.phone !== 'N/A'
            ? technician.phone
            : null,
      },
    };
  }

  if (
    CONTACTABLE_EMERGENCY_STATUSES.has(request.status) &&
    technician.verificationStatus === 'approved' &&
    technician.activeEmergencyRequestId === requestId
  ) {
    profile.phone = typeof technician.phone === 'string'
      ? technician.phone
      : null;
  }
  return { technician: profile };
}

export class EmergencyReviewError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'EmergencyReviewError';
    this.code = code;
  }
}

export async function getEmergencyReview({ db, uid, requestId }) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new EmergencyReviewError(
      'unauthenticated',
      'Authentication is required.',
    );
  }
  if (
    typeof requestId !== 'string' ||
    requestId.trim().length === 0 ||
    requestId !== requestId.trim() ||
    requestId.includes('/')
  ) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'A valid emergency request ID is required.',
    );
  }

  const requestSnapshot = await db
    .collection('emergency_requests')
    .doc(requestId)
    .get();
  if (!requestSnapshot.exists || requestSnapshot.data() == null) {
    throw new EmergencyReviewError('not-found', 'Emergency request not found.');
  }
  if (requestSnapshot.data().customerId !== uid) {
    throw new EmergencyReviewError(
      'permission-denied',
      'Only the requesting customer can view this review.',
    );
  }

  const ratingSnapshot = await db.collection('ratings').doc(requestId).get();
  if (!ratingSnapshot.exists || ratingSnapshot.data() == null) {
    return { review: null };
  }
  const review = ratingSnapshot.data();
  if (review.customerId !== uid) {
    throw new EmergencyReviewError(
      'permission-denied',
      'Only the review owner can view this review.',
    );
  }
  const createdAt =
    review.createdAt != null && typeof review.createdAt.toDate === 'function'
      ? review.createdAt.toDate().toISOString()
      : review.createdAt instanceof Date
        ? review.createdAt.toISOString()
        : null;
  return {
    review: {
      stars: Number.isInteger(review.stars) ? review.stars : null,
      compliments: Array.isArray(review.compliments)
        ? review.compliments.filter((item) => typeof item === 'string')
        : [],
      reviewText: typeof review.reviewText === 'string' ? review.reviewText : '',
      moderationStatus:
        typeof review.moderationStatus === 'string'
          ? review.moderationStatus
          : null,
      createdAt,
    },
  };
}

export async function submitEmergencyReview({
  db,
  fieldValue,
  uid,
  requestId,
  stars,
  compliments,
  reviewText,
  tipAmount,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new EmergencyReviewError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }
  if (!Number.isInteger(stars) || stars < 1 || stars > 5) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'Rating must be between 1 and 5 stars.',
    );
  }
  if (
    !Array.isArray(compliments) ||
    compliments.length > 10 ||
    compliments.some(
      (compliment) =>
        typeof compliment !== 'string' || compliment.length > 100,
    )
  ) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'Review compliments are invalid.',
    );
  }
  if (typeof reviewText !== 'string' || reviewText.trim().length > 1000) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'Written feedback must be 1,000 characters or fewer.',
    );
  }
  if (
    typeof tipAmount !== 'number' ||
    !Number.isFinite(tipAmount) ||
    tipAmount < 0
  ) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'Tip amount cannot be negative.',
    );
  }

  const requestRef = db.collection('emergency_requests').doc(requestId);
  const ratingRef = db.collection('ratings').doc(requestId);
  return db.runTransaction(async (transaction) => {
    const requestSnapshot = await transaction.get(requestRef);
    const ratingSnapshot = await transaction.get(ratingRef);
    if (!requestSnapshot.exists) {
      throw new EmergencyReviewError('not-found', 'Emergency request not found.');
    }

    const request = requestSnapshot.data();
    if (request.customerId !== uid) {
      throw new EmergencyReviewError(
        'permission-denied',
        'Only the requesting customer can review this job.',
      );
    }
    if (request.status !== 'completed') {
      throw new EmergencyReviewError(
        'failed-precondition',
        'Only completed emergency jobs can be reviewed.',
      );
    }
    if (
      typeof request.assignedTechnicianId !== 'string' ||
      request.assignedTechnicianId.trim().length === 0
    ) {
      throw new EmergencyReviewError(
        'failed-precondition',
        'This emergency job has no assigned technician.',
      );
    }
    const technicianRef = db
      .collection('technicians')
      .doc(request.assignedTechnicianId);
    const technicianSnapshot = await transaction.get(technicianRef);
    if (!technicianSnapshot.exists) {
      throw new EmergencyReviewError(
        'not-found',
        'The assigned technician profile was not found.',
      );
    }

    const technician = technicianSnapshot.data();
    if (request.isRated === true || ratingSnapshot.exists) {
      const existingReview = ratingSnapshot.exists
        ? ratingSnapshot.data()
        : null;
      const sameReview =
        request.isRated === true &&
        existingReview?.customerId === uid &&
        existingReview.stars === stars &&
        existingReview.reviewText === reviewText.trim() &&
        existingReview.tipAmount === tipAmount &&
        Array.isArray(existingReview.compliments) &&
        existingReview.compliments.length === compliments.length &&
        existingReview.compliments.every(
          (compliment, index) => compliment === compliments[index],
        );
      if (sameReview) {
        return {
          status: 'submitted',
          rating: technician.rating ?? 0,
          reviewCount: technician.reviewCount ?? 0,
          alreadySubmitted: true,
        };
      }
      throw new EmergencyReviewError(
        'failed-precondition',
        'This emergency job has already been reviewed.',
      );
    }

    const previousReviewCount =
      Number.isInteger(technician.reviewCount) && technician.reviewCount >= 0
        ? technician.reviewCount
        : 0;
    const previousRating =
      typeof technician.rating === 'number' &&
      Number.isFinite(technician.rating) &&
      technician.rating >= 0 &&
      technician.rating <= 5
        ? technician.rating
        : 0;
    const reviewCount = previousReviewCount + 1;
    const rating =
      (previousRating * previousReviewCount + stars) / reviewCount;
    const serverTime = fieldValue.serverTimestamp();

    transaction.set(ratingRef, {
      requestId,
      customerId: uid,
      technicianId: request.assignedTechnicianId,
      stars,
      compliments,
      reviewText: reviewText.trim(),
      tipAmount,
      moderationStatus: 'pending',
      visibility: 'private',
      createdAt: serverTime,
    });
    transaction.update(requestRef, {
      isRated: true,
      rating: stars,
      updatedAt: serverTime,
    });
    transaction.update(technicianRef, {
      rating,
      reviewCount,
      updatedAt: serverTime,
    });

    return { status: 'submitted', rating, reviewCount };
  });
}

export async function getTechnicianReviews({ db, uid }) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new EmergencyReviewError(
      'unauthenticated',
      'Authentication is required.',
    );
  }

  const snapshot = await db
    .collection('ratings')
    .where('technicianId', '==', uid)
    .get();

  const reviews = [];
  const docs = snapshot.docs || [];
  for (const docSnap of docs) {
    const data = docSnap.data();
    if (!data) continue;
    const createdAt =
      data.createdAt != null && typeof data.createdAt.toDate === 'function'
        ? data.createdAt.toDate().toISOString()
        : data.createdAt instanceof Date
          ? data.createdAt.toISOString()
          : null;
    const technicianResponseAt =
      data.technicianResponseAt != null && typeof data.technicianResponseAt.toDate === 'function'
        ? data.technicianResponseAt.toDate().toISOString()
        : data.technicianResponseAt instanceof Date
          ? data.technicianResponseAt.toISOString()
          : null;

    reviews.push({
      requestId: docSnap.id,
      customerId: typeof data.customerId === 'string' ? data.customerId : '',
      technicianId: typeof data.technicianId === 'string' ? data.technicianId : '',
      stars: Number.isInteger(data.stars) ? data.stars : 5,
      compliments: Array.isArray(data.compliments)
        ? data.compliments.filter((item) => typeof item === 'string')
        : [],
      reviewText: typeof data.reviewText === 'string' ? data.reviewText : '',
      moderationStatus: typeof data.moderationStatus === 'string' ? data.moderationStatus : null,
      visibility: typeof data.visibility === 'string' ? data.visibility : null,
      createdAt,
      technicianResponse: typeof data.technicianResponse === 'string' ? data.technicianResponse : null,
      technicianResponseAt,
      technicianResponseModerationStatus: typeof data.technicianResponseModerationStatus === 'string'
        ? data.technicianResponseModerationStatus
        : null,
    });
  }

  reviews.sort((a, b) => {
    if (!a.createdAt) return 1;
    if (!b.createdAt) return -1;
    return new Date(b.createdAt) - new Date(a.createdAt);
  });

  return { reviews };
}

export async function respondToTechnicianReview({
  db,
  fieldValue,
  uid,
  requestId,
  responseText,
}) {
  if (typeof uid !== 'string' || uid.trim().length === 0) {
    throw new EmergencyReviewError('unauthenticated', 'Authentication is required.');
  }
  if (typeof requestId !== 'string' || requestId.trim().length === 0) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'An emergency request ID is required.',
    );
  }
  if (
    typeof responseText !== 'string' ||
    responseText.trim().length === 0 ||
    responseText.trim().length > 1000
  ) {
    throw new EmergencyReviewError(
      'invalid-argument',
      'Response text must be between 1 and 1,000 characters.',
    );
  }

  const ratingRef = db.collection('ratings').doc(requestId);
  return db.runTransaction(async (transaction) => {
    const ratingSnapshot = await transaction.get(ratingRef);
    if (!ratingSnapshot.exists) {
      throw new EmergencyReviewError('not-found', 'Review not found.');
    }

    const review = ratingSnapshot.data();
    if (review.technicianId !== uid) {
      throw new EmergencyReviewError(
        'permission-denied',
        'Only the assigned technician can respond to this review.',
      );
    }

    const serverTime = fieldValue.serverTimestamp();
    transaction.update(ratingRef, {
      technicianResponse: responseText.trim(),
      technicianResponseAt: serverTime,
      technicianResponseModerationStatus: 'pending',
      updatedAt: serverTime,
    });

    return { status: 'submitted', requestId };
  });
}


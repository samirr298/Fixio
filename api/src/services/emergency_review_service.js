export class EmergencyReviewError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'EmergencyReviewError';
    this.code = code;
  }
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

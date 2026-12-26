export async function createPendingCompletionPayment({
  db,
  fieldValue,
  transaction,
  paymentRef,
  jobId,
  jobType,
  technicianId,
  serviceTitle,
  baseAmount,
}) {
  const existingPayment = await transaction.get(paymentRef);
  if (existingPayment.exists) return;
  if (typeof baseAmount !== 'number' || !Number.isFinite(baseAmount) || baseAmount <= 0) {
    return;
  }

  const chargeReferenceField =
    jobType === 'emergency' ? 'emergencyRequestId' : 'bookingId';
  const approvedCharges = await transaction.get(
    db
      .collection('additional_charge_requests')
      .where(chargeReferenceField, '==', jobId),
  );
  const approvedAdditionalAmount = approvedCharges.docs.reduce(
    (total, charge) => {
      const data = charge.data();
      if (data?.status !== 'approved') return total;
      const amount = data.totalAmount;
      return total + (typeof amount === 'number' && Number.isFinite(amount) ? amount : 0);
    },
    0,
  );
  const grossAmount = baseAmount + approvedAdditionalAmount;

  transaction.set(paymentRef, {
    technicianId,
    bookingId: jobId,
    jobType,
    serviceTitle,
    grossAmount,
    platformFee: 0,
    netAmount: grossAmount,
    paymentStatus: 'pending',
    paymentMethod: 'Cash on Completion',
    completedAt: fieldValue.serverTimestamp(),
    notes: 'Awaiting technician confirmation of cash received.',
  });
}

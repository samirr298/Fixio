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
  baseAmountPaisa,
}) {
  const existingPayment = await transaction.get(paymentRef);
  if (existingPayment.exists) return;
  const chargeReferenceField =
    jobType === 'emergency' ? 'emergencyRequestId' : 'bookingId';
  const charges = await transaction.get(
    db
      .collection('additional_charge_requests')
      .where(chargeReferenceField, '==', jobId),
  );
  if (
    charges.docs.some(
      (charge) =>
        String(charge.data()?.status ?? '').toLowerCase() === 'pending',
    )
  ) {
    const error = new Error(
      'Resolve pending additional charge requests before completing the job.',
    );
    error.code = 'failed-precondition';
    throw error;
  }
  if (baseAmountPaisa != null) {
    if (!Number.isSafeInteger(baseAmountPaisa) || baseAmountPaisa <= 0) {
      throw new RangeError('Base payable amount exceeds the safe money range.');
    }
    if (
      typeof baseAmount === 'number' &&
      Number.isFinite(baseAmount) &&
      Math.round(baseAmount * 100) !== baseAmountPaisa
    ) {
      throw new TypeError('The NPR base amount does not match its paisa value.');
    }
  } else if (
    typeof baseAmount !== 'number' ||
    !Number.isFinite(baseAmount) ||
    baseAmount <= 0
  ) {
    return;
  }
  const resolvedBaseAmountPaisa =
    baseAmountPaisa ?? Math.round(baseAmount * 100);
  if (
    !Number.isSafeInteger(resolvedBaseAmountPaisa) ||
    resolvedBaseAmountPaisa <= 0
  ) {
    throw new RangeError('Base payable amount exceeds the safe money range.');
  }

  const approvedAdditionalAmountPaisa = charges.docs.reduce(
    (total, charge) => {
      const data = charge.data();
      if (String(data?.status ?? '').toLowerCase() !== 'approved') {
        return total;
      }
      let amountPaisa;
      if ('totalAmountPaisa' in data) {
        amountPaisa = data.totalAmountPaisa;
      } else {
        const legacyAmount = data.totalAmount;
        if (
          typeof legacyAmount !== 'number' ||
          !Number.isFinite(legacyAmount) ||
          legacyAmount <= 0
        ) {
          throw new TypeError('An approved charge must have a valid amount.');
        }
        amountPaisa = Math.round(legacyAmount * 100);
      }
      if (!Number.isSafeInteger(amountPaisa) || amountPaisa <= 0) {
        throw new RangeError('An approved charge exceeds the safe money range.');
      }
      return total + amountPaisa;
    },
    0,
  );
  const grossAmountPaisa =
    resolvedBaseAmountPaisa + approvedAdditionalAmountPaisa;
  if (!Number.isSafeInteger(grossAmountPaisa)) {
    throw new RangeError('Final payable amount exceeds the safe money range.');
  }
  const grossAmount = grossAmountPaisa / 100;

  transaction.set(paymentRef, {
    technicianId,
    bookingId: jobId,
    jobType,
    serviceTitle,
    currency: 'NPR',
    baseAmountPaisa: resolvedBaseAmountPaisa,
    approvedAdditionalAmountPaisa,
    grossAmountPaisa,
    grossAmount,
    platformFee: 0,
    platformFeePaisa: 0,
    netAmount: grossAmount,
    netAmountPaisa: grossAmountPaisa,
    paymentStatus: 'pending',
    paymentMethod: 'Cash on Completion',
    completedAt: fieldValue.serverTimestamp(),
    notes: 'Awaiting technician confirmation of cash received.',
  });
}

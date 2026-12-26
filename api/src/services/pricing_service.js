const KATHMANDU_TIME_ZONE = 'Asia/Kathmandu';

function ruleDate(value) {
  if (value == null) return null;
  const date =
    typeof value.toDate === 'function'
      ? value.toDate()
      : value instanceof Date
      ? value
      : new Date(value);
  if (!(date instanceof Date) || !Number.isFinite(date.getTime())) {
    throw new TypeError('Pricing rule effective dates must be valid dates.');
  }
  return date;
}

export function activePricingRules(value, now = new Date()) {
  if (value == null || typeof value !== 'object' || value.enabled !== true) {
    return {};
  }
  const effectiveFrom = ruleDate(value.effectiveFrom);
  const effectiveUntil = ruleDate(value.effectiveUntil);
  if (
    (effectiveFrom != null && now < effectiveFrom) ||
    (effectiveUntil != null && now >= effectiveUntil)
  ) {
    return {};
  }
  return value;
}

export async function loadActivePricingRules(db) {
  const snapshot = await db.collection('pricing_rules').doc('default').get();
  return snapshot.exists ? activePricingRules(snapshot.data()) : {};
}

function readPaisa(value, fieldName) {
  if (value == null) return 0;
  if (!Number.isSafeInteger(value) || value < 0) {
    throw new TypeError(`${fieldName} must be a non-negative integer in paisa.`);
  }
  return value;
}

function nprToPaisa(value) {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0) {
    return null;
  }
  const paisa = Math.round(value * 100);
  return Number.isSafeInteger(paisa) && paisa > 0 ? paisa : null;
}

function addComponent(components, key, label, amountPaisa, details = {}) {
  if (amountPaisa <= 0) return;
  components.push({ key, label, amountPaisa, ...details });
}

function parseClock(value) {
  if (typeof value !== 'string') return null;
  const match = value.match(/^([01]\d|2[0-3]):([0-5]\d)$/);
  return match == null ? null : Number(match[1]) * 60 + Number(match[2]);
}

function isWithinNightWindow(date, nightTime) {
  if (!(date instanceof Date) || !Number.isFinite(date.getTime())) return false;
  const parts = new Intl.DateTimeFormat('en-US', {
    timeZone: KATHMANDU_TIME_ZONE,
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
  }).formatToParts(date);
  const now =
    Number(parts.find((part) => part.type === 'hour')?.value ?? 0) * 60 +
    Number(parts.find((part) => part.type === 'minute')?.value ?? 0);
  const start = parseClock(nightTime?.start);
  const end = parseClock(nightTime?.end);
  if (start == null || end == null || start === end) return false;
  return start < end
    ? now >= start && now < end
    : now >= start || now < end;
}

function isWeekend(date) {
  if (!(date instanceof Date) || !Number.isFinite(date.getTime())) return false;
  const weekday = new Intl.DateTimeFormat('en-US', {
    timeZone: KATHMANDU_TIME_ZONE,
    weekday: 'short',
  }).format(date);
  return weekday === 'Sat' || weekday === 'Sun';
}

function localDateKey(date) {
  if (!(date instanceof Date) || !Number.isFinite(date.getTime())) return null;
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: KATHMANDU_TIME_ZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const values = Object.fromEntries(
    parts
      .filter((part) => part.type !== 'literal')
      .map((part) => [part.type, part.value]),
  );
  return `${values.year}-${values.month}-${values.day}`;
}

function bookingScheduledAt(booking) {
  let appointmentDate = booking.appointmentDate;
  if (appointmentDate != null && typeof appointmentDate.toDate === 'function') {
    appointmentDate = appointmentDate.toDate();
  } else if (!(appointmentDate instanceof Date) && appointmentDate != null) {
    appointmentDate = new Date(appointmentDate);
  }
  const dateKey =
    typeof booking.appointmentDateKey === 'string' &&
    /^\d{4}-\d{2}-\d{2}$/.test(booking.appointmentDateKey)
      ? booking.appointmentDateKey
      : localDateKey(appointmentDate);
  const match =
    typeof booking.appointmentTime === 'string' &&
    booking.appointmentTime
      .trim()
      .match(/^(\d{1,2}):([0-5]\d)(?:\s*(AM|PM))?$/i);
  if (dateKey == null || match == null) return appointmentDate;

  let hour = Number(match[1]);
  const minute = Number(match[2]);
  const meridiem = match[3]?.toUpperCase();
  if (meridiem != null) {
    if (hour < 1 || hour > 12) return appointmentDate;
    hour = (hour % 12) + (meridiem === 'PM' ? 12 : 0);
  } else if (hour > 23) {
    return appointmentDate;
  }
  const scheduledAt = new Date(
    `${dateKey}T${String(hour).padStart(2, '0')}:` +
      `${String(minute).padStart(2, '0')}:00+05:45`,
  );
  return Number.isFinite(scheduledAt.getTime()) &&
      localDateKey(scheduledAt) === dateKey
    ? scheduledAt
    : appointmentDate;
}

export function calculatePricingSnapshot({
  technician,
  serviceId,
  rules = {},
  distanceKm = null,
  urgencyLevel = 'standard',
  scheduledAt = null,
  durationMinutes = null,
  customerBudgetPaisa = null,
}) {
  if (rules == null || typeof rules !== 'object' || Array.isArray(rules)) {
    throw new TypeError('The active pricing rules must be an object.');
  }
  if (
    rules.services != null &&
    (typeof rules.services !== 'object' || Array.isArray(rules.services))
  ) {
    throw new TypeError('Pricing services must be an object.');
  }
  const serviceRule = rules.services?.[serviceId] ?? {};
  if (typeof serviceRule !== 'object' || Array.isArray(serviceRule)) {
    throw new TypeError(`services.${serviceId} must be an object.`);
  }
  const components = [];
  const technicianRatePaisa = nprToPaisa(
    technician?.serviceRates?.[serviceId],
  );
  const configuredBasePaisa = readPaisa(
    serviceRule.baseServiceFeePaisa,
    `services.${serviceId}.baseServiceFeePaisa`,
  );
  let basis;

  if (technicianRatePaisa != null) {
    addComponent(
      components,
      'base_service',
      'Technician service fee',
      technicianRatePaisa,
    );
    basis = 'service_rate';
  } else if (configuredBasePaisa > 0) {
    addComponent(
      components,
      'base_service',
      'Base service fee',
      configuredBasePaisa,
    );
    basis = 'pricing_rule';
  }

  const calloutFeePaisa = nprToPaisa(technician?.calloutFee);
  if (calloutFeePaisa != null) {
    addComponent(components, 'callout_fee', 'Call-out fee', calloutFeePaisa);
  }

  const requestedDuration =
    Number.isSafeInteger(durationMinutes) && durationMinutes > 0
      ? durationMinutes
      : serviceRule.estimatedDurationMinutes;
  const durationFeeRate = readPaisa(
    serviceRule.durationFeePaisaPerHour,
    `services.${serviceId}.durationFeePaisaPerHour`,
  );
  if (
    serviceRule.estimatedDurationMinutes != null &&
    (!Number.isSafeInteger(serviceRule.estimatedDurationMinutes) ||
      serviceRule.estimatedDurationMinutes <= 0)
  ) {
    throw new TypeError(
      `services.${serviceId}.estimatedDurationMinutes must be a positive integer.`,
    );
  }
  if (
    Number.isSafeInteger(requestedDuration) &&
    requestedDuration > 0 &&
    durationFeeRate > 0
  ) {
    const durationFeePaisa =
      Math.ceil(requestedDuration / 60) * durationFeeRate;
    if (!Number.isSafeInteger(durationFeePaisa)) {
      throw new RangeError('Calculated duration fee exceeds the safe money range.');
    }
    addComponent(
      components,
      'duration_fee',
      'Estimated duration fee',
      durationFeePaisa,
      { durationMinutes: requestedDuration },
    );
    if (basis == null && durationFeePaisa > 0) basis = 'duration_rule';
  } else if (basis == null) {
    const hourlyRatePaisa = nprToPaisa(technician?.hourlyRate);
    if (hourlyRatePaisa != null) {
      const billableHours = Math.ceil(
        (Number.isSafeInteger(requestedDuration) && requestedDuration > 0
          ? requestedDuration
          : 60) / 60,
      );
      const hourlyEstimate = hourlyRatePaisa * billableHours;
      if (!Number.isSafeInteger(hourlyEstimate)) {
        throw new RangeError('Calculated hourly estimate exceeds the safe money range.');
      }
      addComponent(
        components,
        'duration_fee',
        'Estimated labour',
        hourlyEstimate,
        { durationMinutes: requestedDuration ?? 60 },
      );
      basis = billableHours === 1
        ? 'hourly_rate_first_hour'
        : 'hourly_rate';
    }
  }

  const travelRate = readPaisa(
    rules.travelFeePaisaPerKm,
    'travelFeePaisaPerKm',
  );
  if (
    typeof distanceKm === 'number' &&
    Number.isFinite(distanceKm) &&
    distanceKm >= 0 &&
    travelRate > 0
  ) {
    const travelFeePaisa = Math.round(distanceKm * travelRate);
    if (!Number.isSafeInteger(travelFeePaisa)) {
      throw new RangeError('Calculated travel fee exceeds the safe money range.');
    }
    addComponent(components, 'travel_fee', 'Travel fee', travelFeePaisa, {
      distanceKm: Math.round(distanceKm * 100) / 100,
      distanceMethod: 'straight_line_approximation',
    });
  }

  const urgencyRates = rules.urgencySurchargesPaisa ?? {};
  if (typeof urgencyRates !== 'object' || Array.isArray(urgencyRates)) {
    throw new TypeError('urgencySurchargesPaisa must be an object.');
  }
  for (const [level, amount] of Object.entries(urgencyRates)) {
    readPaisa(amount, `urgencySurchargesPaisa.${level}`);
  }
  const emergencyFallbackSurchargePaisa = readPaisa(
    rules.emergencySurchargePaisa,
    'emergencySurchargePaisa',
  );
  const urgencySurchargePaisa = readPaisa(
    urgencyRates[urgencyLevel] ??
      (urgencyLevel === 'emergency'
        ? emergencyFallbackSurchargePaisa
        : 0),
    `urgencySurchargesPaisa.${urgencyLevel}`,
  );
  const nightTime = rules.nightTime;
  if (
    nightTime != null &&
    (typeof nightTime !== 'object' ||
      Array.isArray(nightTime) ||
      parseClock(nightTime.start) == null ||
      parseClock(nightTime.end) == null ||
      parseClock(nightTime.start) === parseClock(nightTime.end))
  ) {
    throw new TypeError(
      'nightTime requires distinct valid HH:mm start and end values.',
    );
  }
  const nightSurchargePaisa = readPaisa(
    nightTime?.surchargePaisa,
    'nightTime.surchargePaisa',
  );
  const weekendSurchargePaisa = readPaisa(
    rules.weekendSurchargePaisa,
    'weekendSurchargePaisa',
  );
  const holidaySurchargePaisa = readPaisa(
    rules.holidaySurchargePaisa,
    'holidaySurchargePaisa',
  );
  if (
    rules.holidayDateKeys != null &&
    (!Array.isArray(rules.holidayDateKeys) ||
      rules.holidayDateKeys.some(
        (key) =>
          typeof key !== 'string' ||
          !/^\d{4}-\d{2}-\d{2}$/.test(key) ||
          new Date(`${key}T00:00:00.000Z`).toISOString().slice(0, 10) !== key,
      ))
  ) {
    throw new TypeError('holidayDateKeys must contain valid YYYY-MM-DD dates.');
  }
  const timeSurcharges = [];
  if (
    scheduledAt instanceof Date &&
    isWithinNightWindow(scheduledAt, nightTime)
  ) {
    timeSurcharges.push({
      key: 'night_surcharge',
      label: 'Night-time surcharge',
      amountPaisa: nightSurchargePaisa,
    });
  }
  if (isWeekend(scheduledAt)) {
    timeSurcharges.push({
      key: 'weekend_surcharge',
      label: 'Weekend surcharge',
      amountPaisa: weekendSurchargePaisa,
    });
  }
  const dateKey = localDateKey(scheduledAt);
  if (dateKey != null && Array.isArray(rules.holidayDateKeys) &&
      rules.holidayDateKeys.includes(dateKey)) {
    timeSurcharges.push({
      key: 'holiday_surcharge',
      label: 'Holiday surcharge',
      amountPaisa: holidaySurchargePaisa,
    });
  }

  const maximumSurchargePaisa =
    rules.maximumSurchargePaisa == null
      ? null
      : readPaisa(rules.maximumSurchargePaisa, 'maximumSurchargePaisa');
  const minimumPaisa = readPaisa(
    rules.minimumEstimatedPricePaisa,
    'minimumEstimatedPricePaisa',
  );
  const maximumPaisa = readPaisa(
    rules.maximumEstimatedPricePaisa,
    'maximumEstimatedPricePaisa',
  );
  if (maximumPaisa > 0 && minimumPaisa > maximumPaisa) {
    throw new TypeError('The minimum estimate cannot exceed the maximum estimate.');
  }
  const configuredSurcharges = urgencySurchargePaisa +
    timeSurcharges.reduce((sum, surcharge) => sum + surcharge.amountPaisa, 0);
  if (!Number.isSafeInteger(configuredSurcharges)) {
    throw new RangeError('Configured surcharges exceed the safe money range.');
  }
  const surchargeScale =
    maximumSurchargePaisa != null &&
    configuredSurcharges > maximumSurchargePaisa
      ? maximumSurchargePaisa / configuredSurcharges
      : 1;
  addComponent(
    components,
    'urgency_surcharge',
    urgencyLevel === 'emergency' ? 'Emergency surcharge' : 'Urgency surcharge',
    Math.floor(urgencySurchargePaisa * surchargeScale),
  );
  for (const surcharge of timeSurcharges) {
    addComponent(
      components,
      surcharge.key,
      surcharge.label,
      Math.floor(surcharge.amountPaisa * surchargeScale),
    );
  }

  if (basis == null) return null;
  let totalPaisa = components.reduce(
    (total, component) => total + component.amountPaisa,
    0,
  );
  if (!Number.isSafeInteger(totalPaisa)) {
    throw new RangeError('Calculated estimate exceeds the safe money range.');
  }
  const boundedTotal = Math.max(
    minimumPaisa,
    maximumPaisa > 0 ? Math.min(maximumPaisa, totalPaisa) : totalPaisa,
  );
  if (boundedTotal !== totalPaisa) {
    const difference = boundedTotal - totalPaisa;
    components.push({
      key: 'estimate_adjustment',
      label: difference > 0 ? 'Minimum price adjustment' : 'Maximum price adjustment',
      amountPaisa: difference,
    });
    totalPaisa = boundedTotal;
  }

  if (
    customerBudgetPaisa != null &&
    (!Number.isSafeInteger(customerBudgetPaisa) || customerBudgetPaisa < 0)
  ) {
    throw new TypeError('customerBudgetPaisa must be a non-negative integer.');
  }
  return {
    schemaVersion: 1,
    currency: 'NPR',
    totalPaisa,
    totalNpr: totalPaisa / 100,
    basis,
    components,
    distance:
      typeof distanceKm === 'number' && Number.isFinite(distanceKm)
        ? {
            valueKm: Math.round(distanceKm * 100) / 100,
            method: 'straight_line_approximation',
          }
        : null,
    customerBudgetPaisa,
    withinBudget:
      customerBudgetPaisa == null ? null : totalPaisa <= customerBudgetPaisa,
  };
}

export function estimateTechnicianPrice(technician, serviceId) {
  const snapshot = calculatePricingSnapshot({ technician, serviceId });
  return snapshot == null
    ? { amount: null, basis: null }
    : { amount: snapshot.totalNpr, basis: snapshot.basis };
}

export function bookingPricingSnapshot({
  booking,
  technician,
  rules = {},
  distanceKm = null,
  urgencyLevel = 'standard',
}) {
  return calculatePricingSnapshot({
    technician,
    serviceId: booking.serviceId,
    rules,
    distanceKm,
    urgencyLevel,
    scheduledAt: bookingScheduledAt(booking),
    durationMinutes: booking.estimatedDurationMinutes ?? null,
    customerBudgetPaisa: booking.customerBudgetPaisa ?? null,
  });
}

export function estimateBookingPrice(booking, technician, rules = {}) {
  const snapshot = bookingPricingSnapshot({ booking, technician, rules });
  if (snapshot != null) {
    return { amount: snapshot.totalNpr, basis: snapshot.basis };
  }

  const storedAmount = booking.estimatedTotalNpr;
  if (
    typeof storedAmount !== 'number' ||
    !Number.isFinite(storedAmount) ||
    storedAmount <= 0
  ) {
    return { amount: null, basis: null };
  }

  return {
    amount: storedAmount,
    basis:
      typeof booking.estimatedCostBasis === 'string'
        ? booking.estimatedCostBasis
        : null,
  };
}

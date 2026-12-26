import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  bookingPricingSnapshot,
  calculatePricingSnapshot,
  estimateBookingPrice,
  estimateTechnicianPrice,
} from '../src/services/pricing_service.js';

describe('technician price estimates', () => {
  it('uses the service rate and callout fee when configured', () => {
    assert.deepEqual(
      estimateTechnicianPrice(
        {
          serviceRates: { plumbing: 1200 },
          hourlyRate: 900,
          calloutFee: 250,
        },
        'plumbing',
      ),
      { amount: 1450, basis: 'service_rate' },
    );
  });

  it('uses a first-hour estimate when no service rate is configured', () => {
    assert.deepEqual(
      estimateTechnicianPrice(
        { hourlyRate: 900, calloutFee: 250 },
        'plumbing',
      ),
      { amount: 1150, basis: 'hourly_rate_first_hour' },
    );
  });

  it('does not invent an estimate without a positive base rate', () => {
    assert.deepEqual(
      estimateTechnicianPrice(
        { serviceRates: { plumbing: 0 }, hourlyRate: -1, calloutFee: 250 },
        'plumbing',
      ),
      { amount: null, basis: null },
    );
  });

  it('keeps a trusted stored estimate when technician rates are unavailable', () => {
    assert.deepEqual(
      estimateBookingPrice(
        {
          serviceId: 'plumbing',
          estimatedTotalNpr: 1200,
          estimatedCostBasis: 'service_rate',
        },
        {},
      ),
      { amount: 1200, basis: 'service_rate' },
    );
  });

  it('calculates configured factors using integer paisa and keeps budgets informational', () => {
    const snapshot = calculatePricingSnapshot({
      technician: {
        serviceRates: { plumbing: 10.25 },
        calloutFee: 1.25,
      },
      serviceId: 'plumbing',
      distanceKm: 2.5,
      urgencyLevel: 'emergency',
      scheduledAt: new Date('2025-01-06T00:00:00Z'),
      customerBudgetPaisa: 1800,
      rules: {
        travelFeePaisaPerKm: 100,
        urgencySurchargesPaisa: { emergency: 300 },
        nightTime: {
          start: '22:00',
          end: '06:00',
          surchargePaisa: 50,
        },
      },
    });

    assert.equal(snapshot.totalPaisa, 1750);
    assert.equal(snapshot.totalNpr, 17.5);
    assert.equal(snapshot.withinBudget, true);
    assert.equal(
      snapshot.distance.method,
      'straight_line_approximation',
    );
    assert.deepEqual(
      snapshot.components.map(({ key, amountPaisa }) => [key, amountPaisa]),
      [
        ['base_service', 1025],
        ['callout_fee', 125],
        ['travel_fee', 250],
        ['urgency_surcharge', 300],
        ['night_surcharge', 50],
      ],
    );
  });

  it('caps configured surcharges and does not invent a base estimate', () => {
    const capped = calculatePricingSnapshot({
      technician: { serviceRates: { plumbing: 10 } },
      serviceId: 'plumbing',
      urgencyLevel: 'emergency',
      scheduledAt: new Date('2025-01-04T00:00:00Z'),
      rules: {
        urgencySurchargesPaisa: { emergency: 500 },
        weekendSurchargePaisa: 400,
        maximumSurchargePaisa: 600,
      },
    });
    assert.equal(
      capped.components
        .filter((component) => component.key.endsWith('surcharge'))
        .reduce((sum, component) => sum + component.amountPaisa, 0),
      599,
    );

    assert.equal(
      calculatePricingSnapshot({
        technician: { calloutFee: 200 },
        serviceId: 'plumbing',
      }),
      null,
    );
  });

  it('rejects malformed trusted money configuration', () => {
    assert.throws(
      () =>
        calculatePricingSnapshot({
          technician: { serviceRates: { plumbing: 10 } },
          serviceId: 'plumbing',
          rules: { travelFeePaisaPerKm: -1 },
        }),
      /non-negative integer in paisa/,
    );
    assert.throws(
      () =>
        calculatePricingSnapshot({
          technician: { serviceRates: { plumbing: 10 } },
          serviceId: 'plumbing',
          rules: {
            nightTime: { start: 'not-a-time', end: '06:00', surchargePaisa: 1 },
          },
        }),
      /distinct valid HH:mm/,
    );
  });

  it('uses the appointment time rather than the booking creation time', () => {
    const booking = {
      serviceId: 'plumbing',
      appointmentDate: new Date('2025-01-06T00:00:00Z'),
      appointmentDateKey: '2025-01-06',
      appointmentTime: '11:30 PM',
    };
    const rules = {
      nightTime: {
        start: '22:00',
        end: '06:00',
        surchargePaisa: 1000,
      },
    };
    const technician = { serviceRates: { plumbing: 10 } };

    assert.equal(
      bookingPricingSnapshot({ booking, technician, rules }).totalPaisa,
      2000,
    );
    assert.equal(
      bookingPricingSnapshot({
        booking: { ...booking, appointmentTime: '10:00 AM' },
        technician,
        rules,
      }).totalPaisa,
      1000,
    );
  });
});

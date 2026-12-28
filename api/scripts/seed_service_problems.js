import { Timestamp } from 'firebase-admin/firestore';

import { initializeFirebase } from '../src/firebase.js';

const problems = {
  plumbing: [
    ['leaking_tap', 'Leaking tap', 0.5, 1],
    ['blocked_drain', 'Blocked drain', 1, 2],
    ['pipe_leakage', 'Pipe leakage', 1, 3],
    ['toilet_repair', 'Toilet repair', 1, 2],
    ['plumbing_installation', 'Plumbing installation', 2, 4],
    ['other', 'Other', 1, 3],
  ],
  electrical: [
    ['power_outage', 'Power outage', 1, 2],
    ['socket_repair', 'Socket repair', 0.5, 1.5],
    ['switch_repair', 'Switch repair', 0.5, 1],
    ['light_installation', 'Light installation', 1, 2],
    ['wiring_repair', 'Wiring repair', 1, 4],
    ['other', 'Other', 1, 3],
  ],
  heating_ac: [
    ['ac_servicing', 'AC servicing', 1, 2],
    ['ac_not_cooling', 'AC not cooling', 1, 3],
    ['water_leakage', 'Water leakage', 1, 2],
    ['unusual_noise', 'Unusual noise', 1, 2],
    ['ac_installation', 'AC installation', 2, 4],
    ['other', 'Other', 1, 3],
  ],
  appliances: [
    ['washing_machine_repair', 'Washing machine repair', 1, 3],
    ['refrigerator_repair', 'Refrigerator repair', 1, 3],
    ['microwave_repair', 'Microwave repair', 1, 2],
    ['water_heater_repair', 'Water heater repair', 1, 3],
    ['dishwasher_repair', 'Dishwasher repair', 1, 3],
    ['other', 'Other', 1, 3],
  ],
};

const developmentRates = {
  environment: 'development',
  note: 'Illustrative development estimates only; not verified local market prices.',
  currency: 'NPR',
  rates: {
    plumbing: { hourlyLabourRatePaisa: 50000, travelFeePaisa: 20000 },
    electrical: { hourlyLabourRatePaisa: 60000, travelFeePaisa: 20000 },
    heating_ac: { hourlyLabourRatePaisa: 70000, travelFeePaisa: 20000 },
    appliances: { hourlyLabourRatePaisa: 60000, travelFeePaisa: 20000 },
  },
};

async function seed() {
  const { db } = await initializeFirebase();
  const now = Timestamp.now();
  const problemRefs = Object.entries(problems).flatMap(
    ([serviceId, entries]) =>
      entries.map(([slug, name, minLabourHours, maxLabourHours]) => ({
        ref: db.collection('service_problems').doc(`${serviceId}_${slug}`),
        data: {
          serviceId,
          name,
          minLabourHours,
          maxLabourHours,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        },
      })),
  );
  const ratesRef = db.collection('service_labour_rates').doc('default');

  await db.runTransaction(async (transaction) => {
    const snapshots = await Promise.all([
      ...problemRefs.map(({ ref }) => transaction.get(ref)),
      transaction.get(ratesRef),
    ]);
    problemRefs.forEach(({ ref, data }, index) => {
      if (!snapshots[index].exists) transaction.create(ref, data);
    });
    if (!snapshots[problemRefs.length].exists) {
      transaction.create(ratesRef, {
        ...developmentRates,
        createdAt: now,
        updatedAt: now,
      });
    }
  });
  console.log(
    `Checked ${problemRefs.length} service problem records and development rates; existing records were left unchanged.`,
  );
}

seed().catch((error) => {
  console.error('Unable to seed development service problems.', error);
  process.exitCode = 1;
});

import assert from 'node:assert/strict';
import test from 'node:test';

import { buildPlan } from '../scripts/seed-service-catalogue.js';

const existingPlumbingCategories = [
  {
    id: 'MYJ5SK3qNz75XNZFTHBb',
    data: {
      title: 'plumbing',
      icon: 'plumbing',
      subServices: ['tap repair and basin repair'],
      isPopular: true,
    },
  },
  {
    id: 'oz2pXE8jp2Ht43CrAVOf',
    data: {
      title: 'Plumbing',
      icon: 'paint',
      subServices: ['pipe'],
      isPopular: false,
    },
  },
];

const newCategoryIds = {
  electrical: 'generated-electrical',
  heating_ac: 'generated-heating',
  appliances: 'generated-appliances',
  carpentry: 'generated-carpentry',
  painting: 'generated-painting',
};

test('plans categories and active services without inventing existing IDs', () => {
  const plan = buildPlan(existingPlumbingCategories, [], newCategoryIds);

  assert.deepEqual(
    plan.categories.map(({ action }) => action),
    ['reuse', 'create', 'create', 'create', 'create', 'create'],
  );
  assert.equal(
    plan.categories[0].documentPath,
    '/service_categories/MYJ5SK3qNz75XNZFTHBb',
  );
  assert.equal(
    plan.categories[1].documentPath,
    '/service_categories/generated-electrical',
  );
  assert.deepEqual(plan.categories[1].data, {
    title: 'Electrical',
    icon: 'electrical',
    subServices: ['Electrical'],
    isPopular: false,
  });
  assert.deepEqual(
    plan.services.map(({ documentPath }) => documentPath),
    [
      '/services/plumbing',
      '/services/electrical',
      '/services/heating_ac',
      '/services/appliances',
      '/services/carpentry',
      '/services/painting',
    ],
  );
  assert.ok(
    plan.services.every(
      ({ action, data }) => action === 'create' && data.isActive === true,
    ),
  );
  assert.equal(plan.summary.deleteDocuments, 0);
  assert.equal(plan.blocked.length, 0);
});

test('blocks a missing category ID rather than producing a service reference', () => {
  const plan = buildPlan(existingPlumbingCategories, []);

  assert.equal(plan.categories[0].action, 'reuse');
  assert.ok(
    plan.categories.slice(1).every((category) => category.action === 'blocked'),
  );
  assert.equal(plan.services[0].action, 'create');
  assert.ok(
    plan.services.slice(1).every((service) => service.action === 'blocked'),
  );
  assert.equal(plan.summary.deleteDocuments, 0);
});

test('a repeated plan reuses categories and leaves exact services unchanged', () => {
  const firstPlan = buildPlan(
    existingPlumbingCategories,
    [],
    newCategoryIds,
  );
  const createdCategories = firstPlan.categories
    .filter((category) => category.action === 'create')
    .map(({ documentId, data }) => ({ id: documentId, data }));
  const allCategories = [...existingPlumbingCategories, ...createdCategories];
  const services = firstPlan.services.map(({ documentId, data }) => ({
    id: documentId,
    data,
  }));

  const repeatedPlan = buildPlan(allCategories, services);

  assert.ok(
    repeatedPlan.categories.every((category) => category.action === 'reuse'),
  );
  assert.ok(
    repeatedPlan.services.every((service) => service.action === 'unchanged'),
  );
  assert.equal(repeatedPlan.summary.createCategories, 0);
  assert.equal(repeatedPlan.summary.createServices, 0);
  assert.equal(repeatedPlan.summary.updateServices, 0);
  assert.equal(repeatedPlan.blocked.length, 0);
});

test('only reactivates an otherwise exact canonical service document', () => {
  const firstPlan = buildPlan(
    existingPlumbingCategories,
    [],
    newCategoryIds,
  );
  const allCategories = [
    ...existingPlumbingCategories,
    ...firstPlan.categories
      .filter((category) => category.action === 'create')
      .map(({ documentId, data }) => ({ id: documentId, data })),
  ];
  const serviceDocuments = firstPlan.services.map(({ documentId, data }) => ({
    id: documentId,
    data: { ...data },
  }));
  serviceDocuments[0].data.isActive = false;

  const plan = buildPlan(allCategories, serviceDocuments);

  assert.equal(plan.services[0].action, 'update');
  assert.deepEqual(plan.services[0].updates, { isActive: true });
  assert.ok(
    plan.services.slice(1).every((service) => service.action === 'unchanged'),
  );
});

test('does not move legacy service IDs or overwrite conflicting records', () => {
  const legacyServices = [
    {
      id: 'random-plumbing-id',
      data: {
        title: 'Plumbing',
        categoryId: 'MYJ5SK3qNz75XNZFTHBb',
        isActive: true,
      },
    },
    {
      id: 'electrical',
      data: {
        title: 'Electrical',
        categoryId: 'wrong-category',
        isActive: true,
      },
    },
  ];
  const plan = buildPlan(
    existingPlumbingCategories,
    legacyServices,
    newCategoryIds,
  );

  assert.equal(plan.services[0].action, 'blocked');
  assert.equal(plan.services[1].action, 'blocked');
  assert.equal(plan.summary.deleteDocuments, 0);
  assert.ok(plan.blocked.length > 0);
});

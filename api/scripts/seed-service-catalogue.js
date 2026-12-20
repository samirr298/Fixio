import { createHash } from 'node:crypto';
import { pathToFileURL } from 'node:url';

import { initializeFirebase } from '../src/firebase.js';

const PROJECT_ID = 'fixio-99000';

const SERVICE_SPECS = [
  {
    id: 'plumbing',
    title: 'Plumbing',
    categoryIcons: ['plumbing'],
  },
  {
    id: 'electrical',
    title: 'Electrical',
    categoryIcons: ['electrical', 'bolt'],
  },
  {
    id: 'heating_ac',
    title: 'Heating & AC',
    categoryIcons: ['heating', 'ac_unit', 'heating & ac'],
  },
  {
    id: 'appliances',
    title: 'Appliances',
    categoryIcons: ['appliances', 'kitchen'],
  },
  {
    id: 'carpentry',
    title: 'Carpentry',
    categoryIcons: ['carpentry', 'handyman'],
  },
  {
    id: 'painting',
    title: 'Painting',
    categoryIcons: ['painting', 'paint'],
  },
];

const SERVICE_ID_ALIASES = new Map([
  ['plumbing_drainage', 'plumbing'],
  ['plumbing_repair', 'plumbing'],
  ['pipe_leak_expert', 'plumbing'],
  ['pipe_leak_diagnostic_rapid_sealing', 'plumbing'],
  ['drainage_unclogging_jetting', 'plumbing'],
  ['drain_cleaning', 'plumbing'],
  ['bathroom_fixture_installation', 'plumbing'],
  ['water_heater', 'plumbing'],
  ['water_heater_geyser_diagnostic', 'plumbing'],
  ['pex_pvc_pipe_welding', 'plumbing'],
  ['emergency_pipe_leak_repair', 'plumbing'],
  ['full_bathroom_plumbing_inspection', 'plumbing'],
  ['clogged_sink_trap_cleaning', 'plumbing'],
  ['electrical_repair', 'electrical'],
  ['electrical_wiring', 'electrical'],
  ['circuit_breaker', 'electrical'],
  ['carpentry_roofing', 'carpentry'],
  ['carpentry_repair', 'carpentry'],
  ['hvac_maintenance', 'heating_ac'],
  ['appliance_installation', 'appliances'],
]);

function normalizedName(value) {
  return String(value ?? '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
}

function canonicalServiceId(title) {
  const normalized = normalizedName(title);
  return SERVICE_ID_ALIASES.get(normalized) ?? normalized;
}

function categoryData(spec) {
  return {
    title: spec.title,
    icon: spec.categoryIcons[0],
    subServices: [spec.title],
    isPopular: false,
  };
}

function resolveExistingCategory(spec, categoryDocuments) {
  const titleMatches = categoryDocuments.filter(
    (document) =>
      normalizedName(document.data.title) === normalizedName(spec.title),
  );
  const expectedIcons = new Set(spec.categoryIcons.map(normalizedName));
  const iconMatches = titleMatches.filter((document) =>
    expectedIcons.has(normalizedName(document.data.icon)),
  );

  if (iconMatches.length === 1) {
    const data = iconMatches[0].data;
    if (
      !Array.isArray(data.subServices) ||
      typeof data.isPopular !== 'boolean'
    ) {
      return {
        action: 'blocked',
        reason: `Existing category "${spec.title}" is missing required category fields.`,
      };
    }
    return {
      action: 'reuse',
      documentId: iconMatches[0].id,
      data,
      reason: null,
    };
  }
  if (iconMatches.length > 1) {
    return {
      action: 'blocked',
      reason: `Multiple "${spec.title}" categories match supported icons.`,
    };
  }
  if (titleMatches.length > 0) {
    return {
      action: 'blocked',
      reason: `Existing "${spec.title}" category records have no supported icon match.`,
    };
  }
  return { action: 'missing', reason: null };
}

function sameExactService(actual, expected) {
  return (
    actual != null &&
    actual.title === expected.title &&
    actual.categoryId === expected.categoryId &&
    actual.isActive === expected.isActive &&
    Object.keys(actual).sort().join(',') ===
      ['categoryId', 'isActive', 'title'].sort().join(',')
  );
}

function canActivateExistingService(actual, expected) {
  return (
    actual != null &&
    actual.title === expected.title &&
    actual.categoryId === expected.categoryId &&
    actual.isActive === false &&
    Object.keys(actual).sort().join(',') ===
      ['categoryId', 'isActive', 'title'].sort().join(',')
  );
}

export function buildPlan(
  categoryDocuments,
  serviceDocuments,
  plannedCategoryIds = {},
) {
  const categoriesById = new Map(
    categoryDocuments.map((document) => [document.id, document.data]),
  );
  const serviceDocumentsById = new Map(
    serviceDocuments.map((document) => [document.id, document.data]),
  );

  const categories = SERVICE_SPECS.map((spec) => {
    const existing = resolveExistingCategory(spec, categoryDocuments);
    if (existing.action === 'reuse' || existing.action === 'blocked') {
      return {
        serviceId: spec.id,
        documentId: existing.documentId ?? null,
        documentPath: existing.documentId == null
          ? null
          : `/service_categories/${existing.documentId}`,
        action: existing.action,
        data: existing.data ?? null,
        reason: existing.reason,
      };
    }

    const documentId = plannedCategoryIds[spec.id];
    if (typeof documentId !== 'string' || documentId.trim().length === 0) {
      return {
        serviceId: spec.id,
        documentId: null,
        documentPath: null,
        action: 'blocked',
        data: categoryData(spec),
        reason: `No previewed Firestore document ID was supplied for "${spec.title}".`,
      };
    }
    if (categoriesById.has(documentId)) {
      return {
        serviceId: spec.id,
        documentId,
        documentPath: `/service_categories/${documentId}`,
        action: 'blocked',
        data: categoryData(spec),
        reason: `Category document ID "${documentId}" is already occupied.`,
      };
    }

    return {
      serviceId: spec.id,
      documentId,
      documentPath: `/service_categories/${documentId}`,
      action: 'create',
      data: categoryData(spec),
      reason: null,
    };
  });

  const categoriesByServiceId = new Map(
    categories.map((category) => [category.serviceId, category]),
  );
  const services = SERVICE_SPECS.map((spec) => {
    const category = categoriesByServiceId.get(spec.id);
    const categoryId = category?.documentId ?? null;
    const data = {
      title: spec.title,
      categoryId,
      isActive: true,
    };
    const matchingServices = serviceDocuments.filter(
      (document) => canonicalServiceId(document.data.title) === spec.id,
    );
    const existing = serviceDocumentsById.get(spec.id);

    let action = 'create';
    let reason = null;
    let updates = null;
    if (category?.action === 'blocked' || categoryId == null) {
      action = 'blocked';
      reason = `The category mapping for "${spec.title}" is unresolved.`;
    } else if (matchingServices.some((document) => document.id !== spec.id)) {
      action = 'blocked';
      reason = `A matching service exists under a noncanonical document ID; it will not be moved or deleted.`;
    } else if (existing != null && sameExactService(existing, data)) {
      action = 'unchanged';
      reason = 'The exact active service already exists.';
    } else if (canActivateExistingService(existing, data)) {
      action = 'update';
      updates = { isActive: true };
      reason = 'Only isActive will be changed from false to true.';
    } else if (existing != null) {
      action = 'blocked';
      reason = 'The existing service differs from the canonical record and will not be overwritten.';
    }

    return {
      serviceId: spec.id,
      documentId: spec.id,
      documentPath: `/services/${spec.id}`,
      action,
      data,
      updates,
      reason,
    };
  });

  return {
    categories,
    services,
    summary: {
      createCategories: categories.filter((item) => item.action === 'create')
        .length,
      reuseCategories: categories.filter((item) => item.action === 'reuse')
        .length,
      updateCategories: 0,
      createServices: services.filter((item) => item.action === 'create')
        .length,
      updateServices: services.filter((item) => item.action === 'update')
        .length,
      unchangedServices: services.filter((item) => item.action === 'unchanged')
        .length,
      deleteDocuments: 0,
    },
    blocked: [
      ...categories.filter((item) => item.action === 'blocked'),
      ...services.filter((item) => item.action === 'blocked'),
    ],
  };
}

function planFingerprint(plan) {
  const fingerprintData = {
    categories: plan.categories.map(
      ({ serviceId, documentPath, action, data, reason }) => ({
        serviceId,
        documentPath,
        action,
        data,
        reason,
      }),
    ),
    services: plan.services.map(
      ({ serviceId, documentPath, action, data, updates, reason }) => ({
        serviceId,
        documentPath,
        action,
        data,
        updates,
        reason,
      }),
    ),
  };
  return createHash('sha256')
    .update(JSON.stringify(stableValue(fingerprintData)))
    .digest('hex');
}

function stableValue(value) {
  if (Array.isArray(value)) return value.map(stableValue);
  if (value != null && typeof value === 'object') {
    return Object.fromEntries(
      Object.keys(value)
        .sort()
        .map((key) => [key, stableValue(value[key])]),
    );
  }
  return value;
}

function parseArguments(args) {
  const options = { apply: false, categoryIds: {}, confirmPlan: null };
  for (const argument of args) {
    if (argument === '--apply') {
      options.apply = true;
    } else if (argument.startsWith('--category-id=')) {
      const assignment = argument.slice('--category-id='.length);
      const separator = assignment.indexOf('=');
      if (separator <= 0) {
        throw new Error('Use --category-id=<serviceId>=<previewedDocumentId>.');
      }
      const serviceId = assignment.slice(0, separator);
      const documentId = assignment.slice(separator + 1);
      if (options.categoryIds[serviceId] != null || documentId.length === 0) {
        throw new Error(`Invalid or duplicate category ID for "${serviceId}".`);
      }
      options.categoryIds[serviceId] = documentId;
    } else if (argument.startsWith('--confirm-plan=')) {
      options.confirmPlan = argument.slice('--confirm-plan='.length);
    } else {
      throw new Error(
        'Usage: node scripts/seed-service-catalogue.js [--apply --confirm-plan=<fingerprint> --category-id=<serviceId>=<id> ...]',
      );
    }
  }
  if (options.apply !== (options.confirmPlan != null)) {
    throw new Error('--apply and --confirm-plan must be supplied together.');
  }
  return options;
}

function generatePreviewCategoryIds(db, categoryDocuments, providedIds) {
  const ids = { ...providedIds };
  for (const spec of SERVICE_SPECS) {
    if (
      resolveExistingCategory(spec, categoryDocuments).action === 'missing' &&
      ids[spec.id] == null
    ) {
      ids[spec.id] = db.collection('service_categories').doc().id;
    }
  }
  return ids;
}

function firestoreDocuments(snapshot) {
  return snapshot.docs.map((document) => ({
    id: document.id,
    data: document.data(),
  }));
}

function renderPlan(plan, fingerprint) {
  const categoryArguments = plan.categories
    .filter((category) => category.action === 'create')
    .map(
      (category) =>
        `--category-id=${category.serviceId}=${category.documentId}`,
    );
  const applyCommand = plan.blocked.length === 0
    ? [
        'node scripts\\seed-service-catalogue.js',
        '--apply',
        `--confirm-plan=${fingerprint}`,
        ...categoryArguments,
      ].join(' ')
    : null;

  console.log(
    JSON.stringify(
      {
        projectId: PROJECT_ID,
        fingerprint,
        summary: plan.summary,
        categories: plan.categories,
        services: plan.services,
        deletions: [],
        applyCommand,
      },
      null,
      2,
    ),
  );
}

async function main() {
  const options = parseArguments(process.argv.slice(2));
  if (
    process.env.FIREBASE_PROJECT_ID != null &&
    process.env.FIREBASE_PROJECT_ID !== PROJECT_ID
  ) {
    throw new Error(`Refusing to target a project other than ${PROJECT_ID}.`);
  }

  const { db } = await initializeFirebase({
    env: { ...process.env, FIREBASE_PROJECT_ID: PROJECT_ID },
  });
  const categoryCollection = db.collection('service_categories');
  const serviceCollection = db.collection('services');
  const [categoriesSnapshot, servicesSnapshot] = await Promise.all([
    categoryCollection.get(),
    serviceCollection.get(),
  ]);
  const categoryDocuments = firestoreDocuments(categoriesSnapshot);
  const serviceDocuments = firestoreDocuments(servicesSnapshot);
  const plannedCategoryIds = options.apply
    ? options.categoryIds
    : generatePreviewCategoryIds(db, categoryDocuments, options.categoryIds);
  const plan = buildPlan(
    categoryDocuments,
    serviceDocuments,
    plannedCategoryIds,
  );
  const fingerprint = planFingerprint(plan);

  console.log('Preview: no writes or deletions are performed by this command.');
  renderPlan(plan, fingerprint);
  if (plan.blocked.length > 0) {
    process.exitCode = 2;
    return;
  }
  if (!options.apply) return;
  if (options.confirmPlan !== fingerprint) {
    throw new Error(
      'The plan fingerprint does not match this live preview; no writes were performed.',
    );
  }

  const result = await db.runTransaction(async (transaction) => {
    const freshCategoriesSnapshot = await transaction.get(categoryCollection);
    const freshServicesSnapshot = await transaction.get(serviceCollection);
    const freshPlan = buildPlan(
      firestoreDocuments(freshCategoriesSnapshot),
      firestoreDocuments(freshServicesSnapshot),
      options.categoryIds,
    );
    if (
      freshPlan.blocked.length > 0 ||
      planFingerprint(freshPlan) !== options.confirmPlan
    ) {
      throw new Error(
        'Firestore changed after preview; no writes were performed. Rerun the preview.',
      );
    }

    let createdCategories = 0;
    let createdServices = 0;
    let activatedServices = 0;
    for (const category of freshPlan.categories) {
      if (category.action === 'create') {
        transaction.create(
          categoryCollection.doc(category.documentId),
          category.data,
        );
        createdCategories += 1;
      }
    }
    for (const service of freshPlan.services) {
      const reference = serviceCollection.doc(service.documentId);
      if (service.action === 'create') {
        transaction.create(reference, service.data);
        createdServices += 1;
      } else if (service.action === 'update') {
        transaction.update(reference, service.updates);
        activatedServices += 1;
      }
    }
    return { createdCategories, createdServices, activatedServices };
  });
  console.log(`Applied catalogue plan: ${JSON.stringify(result)}.`);
}

if (
  process.argv[1] != null &&
  import.meta.url === pathToFileURL(process.argv[1]).href
) {
  main().catch((error) => {
    console.error(`Catalogue setup aborted: ${error.message}`);
    process.exitCode = 1;
  });
}

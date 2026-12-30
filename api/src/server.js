import { pathToFileURL } from 'node:url';
import { resolve } from 'node:path';

import cors from 'cors';
import express from 'express';
import { FieldValue } from 'firebase-admin/firestore';

import { initializeFirebase } from './firebase.js';
import { createAuthenticate } from './middleware/authenticate.js';
import { createBookingsRouter } from './routes/bookings.js';
import { createAdditionalChargesRouter } from './routes/additional_charges.js';
import { createEmergencyRouter } from './routes/emergency.js';
import { createTechniciansRouter } from './routes/technicians.js';
import { createLabourQuotationsRouter } from './routes/labour_quotations.js';
import { createCloudinaryRouter } from './routes/cloudinary.js';

const JSON_BODY_LIMIT = '32kb';
const ALLOWED_METHODS = ['GET', 'POST', 'OPTIONS'];
const ALLOWED_HEADERS = ['Authorization', 'Content-Type'];
const HTTP_STATUS_BY_CODE = new Map([
  ['unauthenticated', 401],
  ['permission-denied', 403],
  ['cors_origin_denied', 403],
  ['not-found', 404],
  ['invalid-argument', 400],
  ['service_unavailable', 503],
  ['network_error', 503],
  ['failed-precondition', 409],
  ['already-exists', 409],
  ['resource-exhausted', 429],
  ['unavailable', 503],
]);

function validateOrigin(origin) {
  if (typeof origin !== 'string' || origin.length === 0 || origin === '*') {
    throw new Error('CORS origins must be explicit HTTP(S) origins.');
  }

  let parsed;
  try {
    parsed = new URL(origin);
  } catch {
    throw new Error('CORS origins must be valid HTTP(S) origins.');
  }

  const isHttpLoopback =
    parsed.protocol === 'http:' &&
    ['localhost', '127.0.0.1', '[::1]'].includes(parsed.hostname);
  if (
    parsed.origin !== origin ||
    (parsed.protocol !== 'https:' && !isHttpLoopback)
  ) {
    throw new Error('CORS origins must be explicit HTTPS origins.');
  }
  return parsed.origin;
}

export function parseAllowedOrigins(value) {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new Error('CORS_ALLOWED_ORIGINS must contain at least one origin.');
  }

  const origins = value
    .split(',')
    .map((origin) => origin.trim())
    .filter((origin) => origin.length > 0)
    .map(validateOrigin);
  if (origins.length === 0) {
    throw new Error('CORS_ALLOWED_ORIGINS must contain at least one origin.');
  }
  return [...new Set(origins)];
}

function httpError(statusCode, code, message) {
  const error = new Error(message);
  error.statusCode = statusCode;
  error.code = code;
  return error;
}

function errorResponse(error) {
  if (error?.type === 'entity.parse.failed') {
    return {
      statusCode: 400,
      code: 'invalid_json',
      message: 'The request body must be valid JSON.',
    };
  }
  if (error?.type === 'entity.too.large') {
    return {
      statusCode: 413,
      code: 'payload_too_large',
      message: 'The request body exceeds the allowed size.',
    };
  }

  const code = typeof error?.code === 'string' ? error.code : 'internal';
  const statusCode =
    error?.statusCode ?? HTTP_STATUS_BY_CODE.get(code) ?? 500;
  if (statusCode < 500) {
    return {
      statusCode,
      code,
      message:
        code === 'cors_origin_denied'
          ? 'The request origin is not allowed.'
          : code === 'unauthenticated'
            ? 'A valid Firebase ID token is required.'
            : code === 'not_found'
              ? 'The requested resource was not found.'
              : error.message,
    };
  }
  return {
    statusCode: 500,
    code: 'internal',
    message: 'An internal server error occurred.',
  };
}

export function createApp({
  allowedOrigins = parseAllowedOrigins(process.env.CORS_ALLOWED_ORIGINS),
  verifyIdToken,
  db,
  fieldValue = FieldValue,
  messaging,
  cloudinaryConfig = {
    cloudName: process.env.CLOUDINARY_CLOUD_NAME,
    apiKey: process.env.CLOUDINARY_API_KEY,
    apiSecret: process.env.CLOUDINARY_API_SECRET,
  },
} = {}) {
  if (!Array.isArray(allowedOrigins) || allowedOrigins.length === 0) {
    throw new Error('An explicit CORS origin allowlist is required.');
  }
  const allowedOriginSet = new Set(allowedOrigins.map(validateOrigin));
  const authenticate = createAuthenticate({ verifyIdToken });
  const app = express();
  app.disable('x-powered-by');

  app.use(
    cors({
      origin(origin, callback) {
        if (origin == null || allowedOriginSet.has(origin)) {
          return callback(null, true);
        }
        return callback(
          httpError(403, 'cors_origin_denied', 'Origin is not allowed.'),
        );
      },
      methods: ALLOWED_METHODS,
      allowedHeaders: ALLOWED_HEADERS,
      maxAge: 600,
    }),
  );
  app.use(express.json({ limit: JSON_BODY_LIMIT, strict: true }));

  app.get('/health', (req, res) => {
    res.status(200).json({ status: 'ok' });
  });

  app.use(
    '/api/emergency',
    authenticate,
    createEmergencyRouter({ db, fieldValue, messaging }),
  );
  app.use(
    '/api/cloudinary',
    authenticate,
    createCloudinaryRouter({ config: cloudinaryConfig }),
  );
  app.use(
    '/api/bookings',
    authenticate,
    createLabourQuotationsRouter({ db, fieldValue }),
  );
  app.use(
    '/api/bookings',
    authenticate,
    createBookingsRouter({ db, fieldValue, messaging }),
  );
  app.use(
    '/api/additional-charges',
    authenticate,
    createAdditionalChargesRouter({ db, fieldValue, messaging }),
  );
  app.use(
    '/api/technicians',
    authenticate,
    createTechniciansRouter({ db, fieldValue }),
  );

  app.use((req, res, next) => {
    next(httpError(404, 'not_found', 'The requested resource was not found.'));
  });
  app.use((error, req, res, next) => {
    if (res.headersSent) return next(error);
    const response = errorResponse(error);
    if (response.statusCode >= 500) {
      console.error('Unhandled API error.', {
        name: error?.name,
        code: error?.code,
      });
    }
    return res.status(response.statusCode).json({
      error: {
        code: response.code,
        message: response.message,
      },
    });
  });

  return app;
}

export async function startServer({
  env = process.env,
  firebaseInitializer = initializeFirebase,
} = {}) {
  const allowedOrigins = parseAllowedOrigins(env.CORS_ALLOWED_ORIGINS);
  const { auth, db, messaging } = await firebaseInitializer({ env });
  const app = createApp({
    allowedOrigins,
    db,
    messaging,
    cloudinaryConfig: {
      cloudName: env.CLOUDINARY_CLOUD_NAME,
      apiKey: env.CLOUDINARY_API_KEY,
      apiSecret: env.CLOUDINARY_API_SECRET,
    },
    verifyIdToken: (token, checkRevoked) =>
      auth.verifyIdToken(token, checkRevoked),
  });
  const port = Number(env.PORT ?? 10000);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error('PORT must be a valid TCP port.');
  }

  const server = app.listen(port, '0.0.0.0');
  server.headersTimeout = 10_000;
  server.requestTimeout = 30_000;
  server.timeout = 60_000;
  server.keepAliveTimeout = 5_000;
  return server;
}

if (
  process.argv[1] != null &&
  import.meta.url === pathToFileURL(resolve(process.argv[1])).href
) {
  startServer().catch((error) => {
    console.error('API startup failed.', {
      message: error.message,
      code: error.code,
    });
    process.exitCode = 1;
  });
}

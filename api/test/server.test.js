import assert from 'node:assert/strict';
import { once } from 'node:events';
import { afterEach, describe, it } from 'node:test';

import express from 'express';

import { initializeFirebase } from '../src/firebase.js';
import { createAuthenticate } from '../src/middleware/authenticate.js';
import { createApp, parseAllowedOrigins } from '../src/server.js';

const allowedOrigins = ['https://app.fixio.test'];
const servers = new Set();

function invalidTokenError() {
  return Object.assign(new Error('Invalid token'), {
    code: 'auth/invalid-id-token',
  });
}

function testApp() {
  return createApp({
    allowedOrigins,
    verifyIdToken: async (token, checkRevoked) => {
      assert.equal(checkRevoked, true);
      if (token !== 'valid-token') throw invalidTokenError();
      return { uid: 'verified-user' };
    },
  });
}

async function withServer(app, callback) {
  const server = app.listen(0, '127.0.0.1');
  servers.add(server);
  await once(server, 'listening');
  const address = server.address();
  try {
    await callback(`http://127.0.0.1:${address.port}`);
  } finally {
    servers.delete(server);
    await new Promise((resolve, reject) => {
      server.close((error) => (error == null ? resolve() : reject(error)));
    });
  }
}

afterEach(async () => {
  await Promise.all(
    [...servers].map(
      (server) =>
        new Promise((resolve) => {
          server.close(() => resolve());
        }),
    ),
  );
  servers.clear();
});

describe('API foundation', () => {
  it('requires an explicit CORS origin configuration', () => {
    assert.throws(() => parseAllowedOrigins(undefined), /must contain/i);
    assert.throws(() => parseAllowedOrigins('*'), /explicit/i);
  });

  it('fails Firebase initialization when ADC cannot obtain an access token', async () => {
    let credentialChecked = false;
    await assert.rejects(
      initializeFirebase({
        env: { FIREBASE_PROJECT_ID: 'fixio-test' },
        credentialFactory: () => ({
          async getAccessToken() {
            credentialChecked = true;
            throw new Error('No credentials found.');
          },
        }),
      }),
      /Application Default Credentials are unavailable or invalid/,
    );
    assert.equal(credentialChecked, true);
  });

  it('returns a minimal health response without authentication', async () => {
    await withServer(testApp(), async (baseUrl) => {
      const response = await fetch(`${baseUrl}/health`);
      assert.equal(response.status, 200);
      assert.deepEqual(await response.json(), { status: 'ok' });
      assert.equal(response.headers.get('x-powered-by'), null);
    });
  });

  it('rejects missing and invalid Firebase ID tokens with 401', async () => {
    await withServer(testApp(), async (baseUrl) => {
      const missing = await fetch(`${baseUrl}/api/emergency/future`);
      assert.equal(missing.status, 401);
      assert.equal((await missing.json()).error.code, 'unauthenticated');

      const invalid = await fetch(`${baseUrl}/api/emergency/future`, {
        headers: { Authorization: 'Bearer invalid-token' },
      });
      assert.equal(invalid.status, 401);
      assert.equal((await invalid.json()).error.code, 'unauthenticated');
    });
  });

  it('derives req.auth.uid from the verified token, not a body UID', async () => {
    const app = express();
    app.use(express.json());
    app.post(
      '/probe',
      createAuthenticate({
        verifyIdToken: async (token) => {
          assert.equal(token, 'valid-token');
          return { uid: 'verified-user' };
        },
      }),
      (req, res) => res.json({ uid: req.auth.uid }),
    );

    await withServer(app, async (baseUrl) => {
      const response = await fetch(`${baseUrl}/probe`, {
        method: 'POST',
        headers: {
          Authorization: 'Bearer valid-token',
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ uid: 'spoofed-user' }),
      });
      assert.equal(response.status, 200);
      assert.deepEqual(await response.json(), { uid: 'verified-user' });
    });
  });

  it('maps malformed and oversized JSON to 400 and 413', async () => {
    await withServer(testApp(), async (baseUrl) => {
      const malformed = await fetch(`${baseUrl}/api/emergency`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: '{"broken":',
      });
      assert.equal(malformed.status, 400);
      assert.equal((await malformed.json()).error.code, 'invalid_json');

      const oversized = await fetch(`${baseUrl}/api/emergency`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ payload: 'x'.repeat(33 * 1024) }),
      });
      assert.equal(oversized.status, 413);
      assert.equal((await oversized.json()).error.code, 'payload_too_large');
    });
  });

  it('allows only exact origins from the CORS allowlist', async () => {
    await withServer(testApp(), async (baseUrl) => {
      const allowed = await fetch(`${baseUrl}/health`, {
        headers: { Origin: 'https://app.fixio.test' },
      });
      assert.equal(allowed.status, 200);
      assert.equal(
        allowed.headers.get('access-control-allow-origin'),
        'https://app.fixio.test',
      );

      for (const origin of [
        'https://app.fixio.test.evil.example',
        'https://evil-app.fixio.test',
        'http://app.fixio.test',
        'https://unapproved.example',
      ]) {
        const rejected = await fetch(`${baseUrl}/health`, {
          headers: { Origin: origin },
        });
        assert.equal(rejected.status, 403, origin);
        assert.equal(
          (await rejected.json()).error.code,
          'cors_origin_denied',
          origin,
        );
        assert.equal(
          rejected.headers.get('access-control-allow-origin'),
          null,
          origin,
        );
      }
    });
  });
});

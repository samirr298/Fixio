import assert from 'node:assert/strict';
import { createHmac } from 'node:crypto';
import test from 'node:test';

import {
  createCloudinaryUploadSignature,
} from '../src/services/cloudinary_signature_service.js';

test('creates a signature for the fixed upload folder and timestamp', () => {
  const result = createCloudinaryUploadSignature({
    config: {
      cloudName: 'fixio',
      apiKey: 'public-key',
      apiSecret: 'server-only-secret',
    },
    now: () => 1_800_000_000_000,
  });
  const expected = createHmac('sha1', 'server-only-secret')
    .update('folder=fixio/job-photos&timestamp=1800000000')
    .digest('hex');

  assert.equal(result.signature, expected);
  assert.equal(result.folder, 'fixio/job-photos');
  assert.equal(result.apiKey, 'public-key');
});

test('fails explicitly when server secret configuration is absent', () => {
  assert.throws(
    () => createCloudinaryUploadSignature({ config: {} }),
    { code: 'service_unavailable' },
  );
});

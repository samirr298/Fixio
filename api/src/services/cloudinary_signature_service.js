import { createHmac } from 'node:crypto';

export class CloudinarySignatureError extends Error {
  constructor(code, message) {
    super(message);
    this.name = 'CloudinarySignatureError';
    this.code = code;
  }
}

export function createCloudinaryUploadSignature({
  config,
  now = () => Date.now(),
}) {
  const cloudName = config?.cloudName?.trim();
  const apiKey = config?.apiKey?.trim();
  const apiSecret = config?.apiSecret?.trim();
  if (!cloudName || !apiKey || !apiSecret) {
    throw new CloudinarySignatureError(
      'service_unavailable',
      'Cloudinary signed uploads are not configured.',
    );
  }
  const folder = 'fixio/job-photos';
  const timestamp = Math.floor(now() / 1000);
  const parameters = { folder, timestamp };
  const signedPayload = Object.keys(parameters)
    .sort()
    .map((key) => `${key}=${parameters[key]}`)
    .join('&');
  const signature = createHmac('sha1', apiSecret)
    .update(signedPayload)
    .digest('hex');
  return { cloudName, apiKey, folder, timestamp, signature };
}

import { Router } from 'express';

import { createCloudinaryUploadSignature } from '../services/cloudinary_signature_service.js';

export function createCloudinaryRouter({ config }) {
  const router = Router();
  router.post('/signature', (req, res, next) => {
    try {
      return res.status(200).json(createCloudinaryUploadSignature({ config }));
    } catch (error) {
      return next(error);
    }
  });
  return router;
}

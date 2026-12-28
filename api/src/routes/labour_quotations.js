import { Router } from 'express';

import {
  respondToLabourQuotation,
  submitLabourQuotation,
} from '../services/labour_quotation_service.js';

export function createLabourQuotationsRouter({ db, fieldValue }) {
  const router = Router();

  router.post('/quotation', async (req, res, next) => {
    try {
      const result = await submitLabourQuotation({
        db,
        fieldValue,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        pricePaisa: req.body?.pricePaisa,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/quotation/respond', async (req, res, next) => {
    try {
      const result = await respondToLabourQuotation({
        db,
        fieldValue,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        decision: req.body?.decision,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  return router;
}

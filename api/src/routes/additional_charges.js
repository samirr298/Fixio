import { Router } from 'express';

import {
  cancelAdditionalChargeRequest,
  createAdditionalChargeRequest,
  respondToAdditionalCharge,
} from '../services/additional_charge_service.js';

export function createAdditionalChargesRouter({ db, fieldValue, messaging }) {
  const router = Router();

  router.post('/request', async (req, res, next) => {
    try {
      const result = await createAdditionalChargeRequest({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        chargeId: req.body?.chargeId,
        bookingId: req.body?.bookingId,
        emergencyRequestId: req.body?.emergencyRequestId,
        description: req.body?.description,
        reason: req.body?.reason,
        category: req.body?.category,
        labourCostPaisa: req.body?.labourCostPaisa,
        materialCostPaisa: req.body?.materialCostPaisa,
        otherCostPaisa: req.body?.otherCostPaisa,
        totalAmountPaisa: req.body?.totalAmountPaisa,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/respond', async (req, res, next) => {
    try {
      const result = await respondToAdditionalCharge({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        status: req.body?.status,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/cancel', async (req, res, next) => {
    try {
      const result = await cancelAdditionalChargeRequest({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  return router;
}

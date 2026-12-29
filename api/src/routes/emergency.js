import { Router } from 'express';

import {
  declineEmergencyAssignment,
  quoteEmergencyPrice,
  requestEmergencyDispatch,
  respondToEmergencyPriceConfirmation,
  stopEmergencyTechnicianLocationSharing,
  updateEmergencyJobStatus,
  updateEmergencyTechnicianLocation,
  cancelEmergencyRequest,
} from '../services/dispatch_service.js';
import {
  getEmergencyReview,
  submitEmergencyReview,
} from '../services/emergency_review_service.js';

export function createEmergencyRouter({ db, fieldValue, messaging }) {
  const router = Router();

  router.post('/quote', async (req, res, next) => {
    try {
      const result = await quoteEmergencyPrice({
        db,
        fieldValue,
        uid: req.auth.uid,
        category: req.body?.category,
        latitude: req.body?.latitude,
        longitude: req.body?.longitude,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/dispatch', async (req, res, next) => {
    try {
      const result = await requestEmergencyDispatch({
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

  router.post('/price-confirmation', async (req, res, next) => {
    try {
      const result = await respondToEmergencyPriceConfirmation({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        decision: req.body?.decision,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/status', async (req, res, next) => {
    try {
      const result = await updateEmergencyJobStatus({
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

  router.post('/decline', async (req, res, next) => {
    try {
      const result = await declineEmergencyAssignment({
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

  router.post('/review', async (req, res, next) => {
    try {
      const result = await submitEmergencyReview({
        db,
        fieldValue,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        stars: req.body?.stars,
        compliments: req.body?.compliments,
        reviewText: req.body?.reviewText,
        tipAmount: req.body?.tipAmount,
      });

      router.post('/review/details', async (req, res, next) => {
        try {
          const result = await getEmergencyReview({
            db,
            uid: req.auth.uid,
            requestId: req.body?.requestId,
          });
          return res.status(200).json(result);
        } catch (error) {
          return next(error);
        }
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/cancel', async (req, res, next) => {
    try {
      const result = await cancelEmergencyRequest({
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

  router.post('/location', async (req, res, next) => {
    try {
      const result = await updateEmergencyTechnicianLocation({
        db,
        fieldValue,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        latitude: req.body?.latitude,
        longitude: req.body?.longitude,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/location/stop', async (req, res, next) => {
    try {
      const result = await stopEmergencyTechnicianLocationSharing({
        db,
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

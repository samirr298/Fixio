import { Router } from 'express';

import {
  requestEmergencyDispatch,
  stopEmergencyTechnicianLocationSharing,
  updateEmergencyJobStatus,
  updateEmergencyTechnicianLocation,
} from '../services/dispatch_service.js';

export function createEmergencyRouter({ db, fieldValue }) {
  const router = Router();

  router.post('/dispatch', async (req, res, next) => {
    try {
      const result = await requestEmergencyDispatch({
        db,
        fieldValue,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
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
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        status: req.body?.status,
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

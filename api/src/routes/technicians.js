import { Router } from 'express';

import {
  discoverTechnicians,
  getAssignedTechnicianProfile,
} from '../services/technician_profile_service.js';

export function createTechniciansRouter({ db }) {
  const router = Router();

  router.post('/discover', async (req, res, next) => {
    try {
      const result = await discoverTechnicians({
        db,
        uid: req.auth.uid,
        serviceId: req.body?.serviceId,
        technicianIds: req.body?.technicianIds,
        latitude: req.body?.latitude,
        longitude: req.body?.longitude,
        pageSize: req.body?.pageSize,
        cursor: req.body?.cursor,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/assigned-profile', async (req, res, next) => {
    try {
      const result = await getAssignedTechnicianProfile({
        db,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        emergencyRequestId: req.body?.emergencyRequestId,
        technicianId: req.body?.technicianId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  return router;
}

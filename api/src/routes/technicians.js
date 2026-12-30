import { Router } from 'express';
import { FieldValue } from 'firebase-admin/firestore';

import {
  discoverTechnicians,
  getAssignedTechnicianProfile,
} from '../services/technician_profile_service.js';
import {
  getTechnicianReviews,
  respondToTechnicianReview,
} from '../services/emergency_review_service.js';

export function createTechniciansRouter({ db, fieldValue = FieldValue }) {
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

  router.post('/reviews', async (req, res, next) => {
    try {
      const result = await getTechnicianReviews({
        db,
        uid: req.auth.uid,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/respond-review', async (req, res, next) => {
    try {
      const result = await respondToTechnicianReview({
        db,
        fieldValue,
        uid: req.auth.uid,
        requestId: req.body?.requestId,
        responseText: req.body?.responseText,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  return router;
}


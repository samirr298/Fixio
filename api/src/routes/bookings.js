import { Router } from 'express';

import {
  acceptRegularBooking,
  completeRegularBooking,
  dispatchRegularBooking,
  listBookingOffers,
} from '../services/booking_dispatch_service.js';

export function createBookingsRouter({ db, fieldValue, messaging }) {
  const router = Router();

  router.post('/offers', async (req, res, next) => {
    try {
      const result = await listBookingOffers({ db, uid: req.auth.uid });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/dispatch', async (req, res, next) => {
    try {
      const result = await dispatchRegularBooking({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/accept', async (req, res, next) => {
    try {
      const result = await acceptRegularBooking({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/complete', async (req, res, next) => {
    try {
      const result = await completeRegularBooking({
        db,
        fieldValue,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  return router;
}

import { Router } from 'express';

import {
  acceptRegularBooking,
  cancelRegularBooking,
  completeRegularBooking,
  confirmRegularBookingCompletion,
  declineRegularBooking,
  dispatchRegularBooking,
  disputeRegularBookingCompletion,
  getBookingAvailability,
  getRegularBookingPaymentSummary,
  listBookingOffers,
  reportRegularBookingConflict,
  respondToRegularBookingConflict,
  rescheduleRegularBooking,
  startRegularBooking,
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
        releasePreferredTechnicianFallback:
          req.body?.releasePreferredTechnicianFallback,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/availability', async (req, res, next) => {
    try {
      const result = await getBookingAvailability({
        db,
        uid: req.auth.uid,
        serviceId: req.body?.serviceId,
        latitude: req.body?.latitude,
        longitude: req.body?.longitude,
        appointmentDateKey: req.body?.appointmentDateKey,
        appointmentTimes: req.body?.appointmentTimes,
        preferredTechnicianId: req.body?.preferredTechnicianId,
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
        expectedEstimateNpr: req.body?.expectedEstimateNpr,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/decline', async (req, res, next) => {
    try {
      const result = await declineRegularBooking({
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

  router.post('/reschedule', async (req, res, next) => {
    try {
      const result = await rescheduleRegularBooking({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        appointmentDateKey: req.body?.appointmentDateKey,
        appointmentTime: req.body?.appointmentTime,
        reason: req.body?.reason,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/cancel', async (req, res, next) => {
    try {
      const result = await cancelRegularBooking({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        reason: req.body?.reason,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/conflict', async (req, res, next) => {
    try {
      const result = await reportRegularBookingConflict({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        reason: req.body?.reason,
        proposedDateKey: req.body?.proposedDateKey,
        proposedTime: req.body?.proposedTime,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/conflict/respond', async (req, res, next) => {
    try {
      const result = await respondToRegularBookingConflict({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        decision: req.body?.decision,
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
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/start', async (req, res, next) => {
    try {
      const result = await startRegularBooking({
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

  router.post('/confirm-completion', async (req, res, next) => {
    try {
      const result = await confirmRegularBookingCompletion({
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

  router.post('/dispute-completion', async (req, res, next) => {
    try {
      const result = await disputeRegularBookingCompletion({
        db,
        fieldValue,
        messaging,
        uid: req.auth.uid,
        bookingId: req.body?.bookingId,
        reason: req.body?.reason,
      });
      return res.status(200).json(result);
    } catch (error) {
      return next(error);
    }
  });

  router.post('/payment-summary', async (req, res, next) => {
    try {
      const result = await getRegularBookingPaymentSummary({
        db,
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

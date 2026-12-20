import { initializeApp } from 'firebase-admin/app';
import { FieldValue, getFirestore } from 'firebase-admin/firestore';
import { logger } from 'firebase-functions';
import {
  onDocumentCreated,
  onDocumentUpdated,
} from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';

import {
  DispatchError,
  dispatchEmergencyRequest as assignEmergencyRequest,
  cleanupEmergencyLocationOnUpdate as cleanupEmergencyLocationState,
  requestEmergencyDispatch as retryEmergencyDispatch,
  stopEmergencyTechnicianLocationSharing as stopEmergencyLocation,
  updateEmergencyTechnicianLocation as writeEmergencyLocation,
  updateEmergencyJobStatus as setEmergencyJobStatus,
} from './dispatch.js';
import {
  getAssignedTechnicianProfile as loadAssignedTechnicianProfile,
  discoverTechnicians as loadTechnicianDirectory,
  TechnicianProfileError,
} from './technician_profiles.js';

initializeApp();
const db = getFirestore();

export const dispatchEmergencyOnCreate = onDocumentCreated(
  {
    document: 'emergency_requests/{requestId}',
    retry: true,
  },
  async (event) => {
    try {
      return await assignEmergencyRequest({
        db,
        fieldValue: FieldValue,
        requestId: event.params.requestId,
      });
    } catch (error) {
      logger.error('Emergency dispatch trigger failed.', {
        requestId: event.params.requestId,
        error,
      });
      throw error;
    }
  },
);

export const cleanupEmergencyLocationOnUpdate = onDocumentUpdated(
  {
    document: 'emergency_requests/{requestId}',
    retry: true,
  },
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    const terminal = ['completed', 'cancelled'].includes(after.status);
    const assignmentChanged =
      before.assignedTechnicianId != null &&
      before.assignedTechnicianId !== after.assignedTechnicianId;
    if (!terminal && !assignmentChanged) return;

    try {
      await cleanupEmergencyLocationState({
        db,
        fieldValue: FieldValue,
        requestId: event.params.requestId,
        previousTechnicianId: before.assignedTechnicianId,
      });
    } catch (error) {
      logger.error('Emergency location cleanup failed.', {
        requestId: event.params.requestId,
        error,
      });
      throw error;
    }
  },
);

function callableError(error) {
  if (error instanceof DispatchError) {
    return new HttpsError(error.code, error.message);
  }
  logger.error('Emergency dispatch callable failed.', error);
  return new HttpsError(
    'internal',
    'The emergency dispatch request could not be processed.',
  );
}

export const requestEmergencyDispatch = onCall(async (call) => {
  try {
    return await retryEmergencyDispatch({
      db,
      fieldValue: FieldValue,
      uid: call.auth?.uid,
      requestId: call.data?.requestId,
    });
  } catch (error) {
    throw callableError(error);
  }
});

export const updateEmergencyJobStatus = onCall(async (call) => {
  try {
    return await setEmergencyJobStatus({
      db,
      fieldValue: FieldValue,
      uid: call.auth?.uid,
      requestId: call.data?.requestId,
      status: call.data?.status,
    });
  } catch (error) {
    throw callableError(error);
  }
});

export const updateEmergencyTechnicianLocation = onCall(async (call) => {
  try {
    return await writeEmergencyLocation({
      db,
      fieldValue: FieldValue,
      uid: call.auth?.uid,
      requestId: call.data?.requestId,
      latitude: call.data?.latitude,
      longitude: call.data?.longitude,
    });
  } catch (error) {
    throw callableError(error);
  }
});

export const stopEmergencyTechnicianLocationSharing = onCall(async (call) => {
  try {
    return await stopEmergencyLocation({
      db,
      uid: call.auth?.uid,
      requestId: call.data?.requestId,
    });
  } catch (error) {
    throw callableError(error);
  }
});

function technicianProfileCallableError(error) {
  if (error instanceof TechnicianProfileError) {
    return new HttpsError(error.code, error.message);
  }
  logger.error('Technician profile callable failed.', error);
  return new HttpsError(
    'internal',
    'The technician profile request could not be processed.',
  );
}

export const discoverTechnicians = onCall(async (call) => {
  try {
    return await loadTechnicianDirectory({
      db,
      uid: call.auth?.uid,
      serviceId: call.data?.serviceId,
      technicianIds: call.data?.technicianIds,
      latitude: call.data?.latitude,
      longitude: call.data?.longitude,
      pageSize: call.data?.pageSize,
      cursor: call.data?.cursor,
    });
  } catch (error) {
    throw technicianProfileCallableError(error);
  }
});

export const getAssignedTechnicianProfile = onCall(async (call) => {
  try {
    return await loadAssignedTechnicianProfile({
      db,
      uid: call.auth?.uid,
      bookingId: call.data?.bookingId,
      emergencyRequestId: call.data?.emergencyRequestId,
      technicianId: call.data?.technicianId,
    });
  } catch (error) {
    throw technicianProfileCallableError(error);
  }
});

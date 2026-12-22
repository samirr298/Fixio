import { applicationDefault, getApps, initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';

const APP_NAME = 'fixio-external-api';

export async function initializeFirebase({
  env = process.env,
  credentialFactory = applicationDefault,
} = {}) {
  const projectId = env.FIREBASE_PROJECT_ID?.trim();
  if (!projectId) {
    throw new Error('FIREBASE_PROJECT_ID must be configured.');
  }

  let credential;
  try {
    credential = credentialFactory();
    await credential.getAccessToken();
  } catch {
    throw new Error(
      'Firebase Application Default Credentials are unavailable or invalid.',
    );
  }

  let app = getApps().find((candidate) => candidate.name === APP_NAME);
  if (app != null && app.options.projectId !== projectId) {
    throw new Error('The initialized Firebase project does not match configuration.');
  }
  if (app == null) {
    app = initializeApp(
      {
        credential,
        projectId,
      },
      APP_NAME,
    );
  }

  return {
    app,
    auth: getAuth(app),
    db: getFirestore(app),
    messaging: getMessaging(app),
  };
}

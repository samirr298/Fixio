const INVALID_TOKEN_CODES = new Set([
  'auth/argument-error',
  'auth/id-token-expired',
  'auth/id-token-revoked',
  'auth/invalid-credential',
  'auth/invalid-id-token',
  'auth/user-disabled',
]);

function unauthenticatedError() {
  const error = new Error('A valid Firebase ID token is required.');
  error.statusCode = 401;
  error.code = 'unauthenticated';
  return error;
}

export function createAuthenticate({ verifyIdToken } = {}) {
  if (typeof verifyIdToken !== 'function') {
    throw new TypeError('A Firebase ID-token verifier is required.');
  }

  return async function authenticate(req, res, next) {
    const authorization = req.get('authorization');
    const match =
      typeof authorization === 'string'
        ? /^Bearer\s+([^\s]+)$/i.exec(authorization)
        : null;
    if (match == null) {
      return next(unauthenticatedError());
    }

    try {
      const decodedToken = await verifyIdToken(match[1], true);
      if (
        decodedToken == null ||
        typeof decodedToken.uid !== 'string' ||
        decodedToken.uid.trim().length === 0
      ) {
        return next(unauthenticatedError());
      }

      req.auth = Object.freeze({ uid: decodedToken.uid });
      return next();
    } catch (error) {
      if (INVALID_TOKEN_CODES.has(error?.code)) {
        return next(unauthenticatedError());
      }
      return next(error);
    }
  };
}

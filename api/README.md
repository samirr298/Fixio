# Fixio Express API

The API uses Node.js 24 and starts with `npm start`. Render's configured start
command is `npm start`; the server binds to `process.env.PORT` and falls back
to port `10000` for local development. `GET /health` is unauthenticated and
returns only `{ "status": "ok" }`.

## Render configuration

The repository's `render.yaml` configures a free web service rooted at `api/`,
with `npm ci`, `npm start`, and `/health` as its health check. Automatic deploys
are disabled. Set the following values in the Render service:

| Variable | Required value |
| --- | --- |
| `NODE_VERSION` | `24` |
| `NODE_ENV` | `production` |
| `FIREBASE_PROJECT_ID` | `fixio-99000` |
| `CORS_ALLOWED_ORIGINS` | A comma-separated list of exact HTTPS origins for the web clients; do not use `*` or include URL paths. |
| `GOOGLE_APPLICATION_CREDENTIALS` | `/etc/secrets/firebase-admin.json` when using a Render Secret File. |
| `PORT` | Supplied by Render; do not set a fixed production port. |

Add the Firebase service-account JSON in Render as a **Secret File** named
`firebase-admin.json`, mounted at `/etc/secrets/firebase-admin.json`. The API
uses Firebase Admin Application Default Credentials and verifies that it can
obtain an access token before it starts listening. Never commit the JSON file,
put its contents in this repository, or expose it to Flutter.

The service account must have only the Firebase/Firestore permissions required
by the API. Configure the exact production web origins in
`CORS_ALLOWED_ORIGINS`; requests without an `Origin` header are supported for
native clients, but API routes still require a valid Firebase ID token.

## Local checks

```powershell
npm test
```

For local execution, set `FIREBASE_PROJECT_ID`, `CORS_ALLOWED_ORIGINS`, and
valid Application Default Credentials in the environment. `PORT` is optional.

## Firestore service catalogue setup

From this directory, run the setup script without arguments to read the current
catalogue and print a proposed plan. The preview includes generated category
document IDs, all service document paths, any limited `isActive` updates, and a
plan fingerprint. It performs no writes or deletions.

```powershell
node scripts\seed-service-catalogue.js
```

Review the entire preview before running the exact `applyCommand` printed at
the end. The apply command requires that preview's fingerprint and generated
category IDs; it re-reads both collections transactionally and refuses to
write if the live plan changed. The script reuses a unique existing category
matching the expected title and supported icon, never updates or deletes
categories, creates only missing categories and services, and only activates a
canonical service when its other fields already match exactly.

The script targets `fixio-99000` using Application Default Credentials. Run it
with an authorized operator identity; do not put credentials in the repository.

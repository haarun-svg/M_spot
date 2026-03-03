# Firebase project setup (dev + prod)

This repo uses two Firebase projects for environment separation:

- `dev` -> `mspot-dev`
- `prod` -> `mspot-prod`

Project aliases are defined in the repo root `.firebaserc`.

## Create projects

1. Create projects in Firebase Console:
   - `mspot-dev`
   - `mspot-prod`
2. Enable required products in each project:
   - Firestore
   - Storage
   - Authentication
   - Cloud Functions

## Access controls (least privilege)

- Create Google Group: `mspot-admins@<org-domain>`
- Grant group roles in each project:
  - `Firebase Admin`
  - `Cloud Functions Developer`
  - `Cloud Datastore User`
  - `Storage Admin`
- Grant CI service account roles:
  - `Firebase Admin`
  - `Service Account User`
  - `Cloud Functions Developer`

Use group-based IAM assignments only; avoid user-by-user role grants.

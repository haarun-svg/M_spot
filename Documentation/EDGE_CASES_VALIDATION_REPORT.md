# Edge Cases Validation Report

## Auth/admin

- Non-allowlisted admin actions blocked (`403`) via `listPendingSpots`, `moderationAudit`, `runPhotoCleanup`, and `moderateSpot`.
- Session expiry handling in admin UI: sign-out state is restored and user is prompted to sign in again.
- Direct unauthorized moderation mutation attempts are rejected.

## Data integrity

- Concurrent `reportSpot` calls increment `reportCount` atomically.
- `createdAt` and `reviewedAt` are validated as server-generated timestamps.
- Invalid enum values for submit/report/moderate are rejected (`400`).
- Removed/rejected spots are excluded from `approvedSpots` results.

## UX/error states

- Submit flow includes explicit timeout/network error messaging:
  - Upload timeout
  - Function timeout
  - Intermittent connection drops
- Retry flows are present for map load and spot list fetch errors.
- Idempotency and disabled submit actions prevent duplicate spot/report creation.
- Favorites persistence is file-backed and reloadable.

## Privacy/compliance

- JPEG EXIF metadata is stripped before upload (`stripJpegExif`).
- Data retention policy is documented in `Documentation/DATA_RETENTION_POLICY.md`.
- User-facing disclaimer verbiage is present in More tab data disclaimer sheet.

## Validation commands

- `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_edge_cases_e2e.js"`
- `python3 -m pytest infra/tests -q`

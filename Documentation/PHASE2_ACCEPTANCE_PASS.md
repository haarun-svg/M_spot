# Phase 2 Acceptance Pass

## Section 13 checklist (PRD)

- [x] User can browse approved spots on map with clusters.
  - PASS: `mobile/app/lib/screens/map_tab.dart` supports clustered marker cards when zoomed out.
- [x] User can filter by Central/North/Downtown.
  - PASS: map filter chips (`All`, `Central`, `North`, `Downtown`) are wired in map state.
- [x] User can submit a spot (stored pending).
  - PASS: `submitSpot` endpoint writes `status: pending` and `createdAt` server timestamp.
- [x] Admin can approve/reject; approved spot appears for all users.
  - PASS: admin queue + moderation actions call `moderateSpot`; approved list reads via `approvedSpots`.
- [x] User can favorite/unfavorite; persists locally across app restarts.
  - PASS: favorites are persisted to local file storage in `FavoritesLocalStore`.

## Validation evidence

- Emulator vertical slice command:
  - `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_vertical_slice_e2e.js"`
- Submit spot E2E command:
  - `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_submit_spot_e2e.js"`
- Regression tests:
  - `python3 -m pytest infra/tests -q`

## Gaps and blockers log

- Gap: admin queue and moderation were missing from the web panel.
  - Fix: added pending queue list, detail panel with map preview, and approve/reject actions.
- Gap: favorites were not persisted locally.
  - Fix: added `mobile/app/lib/services/favorites_local_store.dart` and Favorites tab unavailable handling.
- Gap: report flow was missing from spot detail.
  - Fix: added report reason picker, optional details, backend report creation, and atomic report count increment.

No open blockers remain for Phase 2 scope.

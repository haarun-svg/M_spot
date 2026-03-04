# Phase 4 Quality and Performance Report

## Smoke journeys

- Browse approved spots: covered by `functions/verify_phase4_smoke_e2e.js` (`approvedSpots`).
- Submit pending spot: covered by `functions/verify_phase4_smoke_e2e.js` (`submitSpot`).
- Approve in admin flow: covered by `functions/verify_phase4_smoke_e2e.js` (`moderateSpot`).
- Favorite data path: covered by `functions/verify_phase4_smoke_e2e.js` (`lookupSpots` for favorite ID hydration).
- Report flow: covered by `functions/verify_phase4_smoke_e2e.js` (`reportSpot`).

## Performance validation

- Large approved dataset query benchmarked with `functions/verify_map_performance_e2e.js`.
- Dataset size: 450 approved spots.
- Pass threshold: `approvedSpots` response under 2500ms in emulator.
- Latest emulator result: `durationMs=103`, `returned=451` (pass).

## Edge behavior checks

- Denied location permission behavior:
  - `mobile/app/lib/screens/map_tab.dart` displays recenter fallback text and SnackBar.
- Offline / poor network behavior:
  - `mobile/app/lib/screens/map_tab.dart` shows offline-aware error messaging and retry action.
- No-photo path:
  - Spot detail renders explicit no-photo state.
  - `functions/verify_malformed_inputs_e2e.js` verifies no-photo submit success.
- Malformed input handling:
  - `functions/verify_malformed_inputs_e2e.js` asserts 400 responses for invalid submit/report/moderation/filter payloads.

## Commands used

- `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_phase4_smoke_e2e.js"`
- `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_map_performance_e2e.js"`
- `npx firebase-tools@13.35.1 emulators:exec --project mspot-dev --only functions,firestore "node functions/verify_malformed_inputs_e2e.js"`

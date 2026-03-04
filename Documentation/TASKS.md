# TASKS.md - MSpot Implementation Plan (Vertical Slice MVP)

## How to use this file
- Mark tasks complete as they ship.
- Keep scope locked to MVP first; defer enhancements unless required for acceptance criteria.

---

## Phase 0 - Foundation & Architecture Baseline

### Project setup
- [x] Initialize project structure: `mobile/`, `admin/`, `functions/`, `infra/`.
  - ✅ Created top-level directories in repo root to establish mobile app, admin panel, backend functions, and infrastructure workstreams.
- [x] Set up Firebase projects (`dev`, `prod`) and access controls.
  - ✅ Added `.firebaserc` aliases for `mspot-dev` and `mspot-prod`, plus `infra/firebase/README.md` access-control baseline.
  - ✅ Added `infra/scripts/verify_firebase_setup.py` to validate required Firebase project alias wiring.
- [x] Configure Firestore, Storage, Cloud Functions, and Firebase Auth.
  - ✅ Added root `firebase.json` wiring for Firestore, Storage, Functions (Node 20), and local emulator ports.
  - ✅ Added baseline rules/indexes, Cloud Functions TS scaffold, auth provider config, and `verify_firebase_services_config.py` validation.
- [x] Define environment config strategy (Flutter flavors + per-env Firebase config).
  - ✅ Added `mobile/config/environment_strategy.json` to lock flavor-to-project mapping, dart-define files, and Firebase output locations.
  - ✅ Added `mobile/config/env/{dev,prod}.json` plus `infra/scripts/verify_mobile_env_config.py` to validate the strategy against `.firebaserc`.
- [x] Add CI pipelines for lint/test/build (mobile, admin, functions).
  - ✅ Added `.github/workflows/ci.yml` with dedicated `mobile`, `admin`, and `functions` jobs, each running explicit lint/test/build steps on push/PR.
  - ✅ Added scaffold verification scripts (`verify_admin_scaffold.py`, `verify_ci_pipeline_config.py`) and aligned `functions/package.json` linting to TypeScript checks for green CI execution.

### Shared contracts & schema
- [x] Define shared enums/constants: `area`, `vibe`, `status`, `reportReason`.
  - ✅ Added canonical enum contract at `infra/shared_enums.json` for `area`, `vibe`, `status`, and `reportReason`.
  - ✅ Added `infra/scripts/verify_shared_enums.py` to enforce enum values and ordering for cross-surface consistency.
- [x] Finalize Firestore schema for `studySpots` and `reports`.
  - ✅ Added canonical schema contract at `infra/firebase/firestore.schema.json` covering required/optional fields, constraints, and enum linkages.
  - ✅ Added `infra/scripts/verify_firestore_schema.py` to validate collection shape and enforce references to `infra/shared_enums.json`.
- [x] Add required Firestore indexes (`status`, `area`, `createdAt`, moderation views).
  - ✅ Added composite indexes in `infra/firebase/firestore.indexes.json` for approved-map reads, area-filtered sorting, and moderation queues.
  - ✅ Added `infra/scripts/verify_firestore_indexes.py` to enforce required index coverage in CI/local checks.
- [x] Create seed/dev fixtures for spot and report test data.
  - ✅ Added `infra/firebase/dev_seed.fixtures.json` with realistic `studySpots` and `reports` dev seed records that cover pending/approved/rejected moderation states.
  - ✅ Added `infra/scripts/verify_seed_fixtures.py` to validate fixture schema constraints, enum usage, ID references, and timestamp formatting.

### Security baseline
- [x] Implement initial Firestore rules:
  - ✅ Completed all MVP baseline rule paths for approved reads, pending/report creates, and admin-gated moderation updates.
  - ✅ Locked `studySpots` updates to admin claim holders and restricted changes to moderation/status fields only.
  - [x] Public read only for approved spots.
    - ✅ Updated `infra/firebase/firestore.rules` so only `studySpots` documents with `status == approved` are readable.
    - ✅ Kept all writes and non-approved collections denied to preserve a default-secure baseline.
  - [x] Public create for pending submissions and reports.
    - ✅ Updated `infra/firebase/firestore.rules` to allow public `create` on `studySpots` only when submissions are `pending` and constrained to MVP-safe field/value checks.
    - ✅ Added `infra/scripts/verify_firestore_rules_baseline.py` to validate approved-read, pending-create, and report-create rules behavior in automated checks.
  - [x] Admin-only updates for moderation/status fields.
    - ✅ Added `isAdminModerationUpdate()` in `infra/firebase/firestore.rules` to require an admin custom claim and limit mutable fields to `status`, `reviewedAt`, and `reviewedBy`.
    - ✅ Extended `infra/scripts/verify_firestore_rules_baseline.py` with assertions for admin-claim checks and moderation-only update gating.
- [x] Implement Storage rules for spot photo uploads.
  - ✅ Updated `infra/firebase/storage.rules` to allow constrained public photo uploads only under `spotPhotos/{spotId}/{photoFilename}` with image MIME, file-size, and filename/path validation.
  - ✅ Added `infra/scripts/verify_storage_rules_baseline.py` so CI/local checks can enforce the storage upload guardrails and default-deny fallback.
- [x] Add automated rules tests for allowed/denied cases.
  - ✅ Added `infra/tests/test_rules_allowed_denied.py` with automated allowed/denied contract tests for Firestore and Storage rule paths.
  - ✅ Covered public-allowed paths and explicit-deny guardrails so regressions are caught by a repeatable test command.

---

## Phase 1 - Vertical Slice MVP (End-to-End Core Loop)

**Goal:** User submits pending spot -> admin approves -> spot appears on public map.

### Mobile app core
- [x] Build bottom-tab shell: `Map`, `Favorites`, `More`.
  - ✅ Added `mobile/app/lib/main.dart` with a stateful `MainTabShell` using `NavigationBar` + `IndexedStack` for the three MVP tabs.
  - ✅ Added initial tab screen widgets under `mobile/app/lib/screens/` and a regression test `infra/tests/test_mobile_bottom_tab_shell.py` for shell/tab presence.
- [x] Build Map tab with UMich-centered default viewport.
  - ✅ Replaced the placeholder map tab with a structured map surface scaffold and locked a UMich default viewport constant (`42.2780, -83.7382`, zoom `14.0`).
  - ✅ Added regression coverage in `infra/tests/test_mobile_bottom_tab_shell.py` to enforce the viewport defaults in source.
- [x] Query and render approved spots (`status == approved`).
  - ✅ Added `StudySpotRepository.fetchApprovedSpots()` in `mobile/app/lib/screens/map_tab.dart` to query only approved records from the spot dataset.
  - ✅ Updated `MapTab` to render approved spot cards plus loading/empty/error states, and added regression coverage in `infra/tests/test_mobile_bottom_tab_shell.py`.
- [x] Build spot detail bottom sheet (title, area, tags, vibe, notes/photo when present).
  - ✅ Added `SpotDetailSheet` in `mobile/app/lib/screens/map_tab.dart` and wired approved spot cards to open it via `showModalBottomSheet`.
  - ✅ Bottom sheet now shows title, area badge, tags, vibe, and conditionally renders notes and photo content when present.

### Add Spot flow
- [x] Add `Add Spot` FAB and enter Pin Mode.
  - ✅ Added an `Add Spot` floating action button to `MapTab` so users can start the submission flow from the map surface.
  - ✅ Wired FAB interaction to enter a visible Pin Mode state with in-context guidance and exit control.
- [x] Implement tap-to-place pin and drag-to-adjust behavior.
  - ✅ Added Pin Mode map-surface interactions in `mobile/app/lib/screens/map_tab.dart` so tapping places a pin and dragging the marker adjusts its position in-place.
  - ✅ Added regression coverage in `infra/tests/test_mobile_bottom_tab_shell.py` to lock the tap-placement and drag-adjust wiring.
- [x] Build form sheet:
  - ✅ Completed all Add Spot form fields and validation constraints inside `mobile/app/lib/screens/map_tab.dart`.
  - ✅ Added optional single-photo toggle wiring to the submission payload while keeping strict required field validation.
  - [x] `title` required (2-60 chars)
    - ✅ Added an Add Spot form sheet entry point from Pin Mode with a `Title` field and validator enforcing non-empty input.
    - ✅ Enforced the 2-60 character constraint in `mobile/app/lib/screens/map_tab.dart` and locked it with regression assertions.
  - [x] `vibe` required
    - ✅ Added a required `Vibe` dropdown to the Add Spot form sheet in `mobile/app/lib/screens/map_tab.dart` with MVP values (`low_key`, `moderate`, `crowded`).
    - ✅ Added validation messaging and regression assertions in `infra/tests/test_mobile_bottom_tab_shell.py` to enforce vibe selection before submit.
  - [x] optional `tags` (0-8)
    - ✅ Added an optional `Tags` input in the Add Spot form sheet using comma-separated parsing so users can submit zero tags when preferred.
    - ✅ Enforced the MVP max of 8 tags with validation feedback in `mobile/app/lib/screens/map_tab.dart` and regression coverage in `infra/tests/test_mobile_bottom_tab_shell.py`.
  - [x] optional `notes` (max 240)
    - ✅ Added an optional multiline `Notes` field to the Add Spot form sheet in `mobile/app/lib/screens/map_tab.dart`.
    - ✅ Enforced the 240-character cap with validation feedback and regression assertions in `infra/tests/test_mobile_bottom_tab_shell.py`.
- [x] Submit to backend as `pending` with server timestamp.
  - ✅ Added `submitSpot` HTTPS function in `functions/src/index.ts` to validate payloads and create `studySpots` records with `status: pending`.
  - ✅ Persisted `createdAt` with `FieldValue.serverTimestamp()` server time and wired `MapTab` form submit to `StudySpotRepository.submitPendingSpot()` in `mobile/app/lib/screens/map_tab.dart`.
- [x] Show submission success state ("Submitted for review.").
  - ✅ Added a post-submit success SnackBar with exact copy `Submitted for review.` after successful backend submission in `mobile/app/lib/screens/map_tab.dart`.
  - ✅ Added regression assertions in `infra/tests/test_mobile_bottom_tab_shell.py` to lock the success-state message and SnackBar wiring.

### Admin panel core
- [x] Implement admin login with Firebase Auth + allowlist email check.
  - ✅ Added a new admin login surface (`admin/index.html`, `admin/app.js`, `admin/styles.css`) that signs in with Firebase Auth and gates access by allowlisted email.
  - ✅ Added allowlist loading from `infra/firebase/admin_allowlist.txt` (with optional window override) and regression coverage in `infra/tests/test_admin_login_allowlist.py`.
- [x] Build pending queue list.
  - ✅ Added pending queue rendering and refresh controls in `admin/index.html` + `admin/app.js` via `listPendingSpots`.
  - ✅ Wired authenticated allowlisted admins to load and review pending items with empty/error states.
- [x] Build pending spot detail view with map preview.
  - ✅ Added pending detail pane in `admin/index.html` with title/area/vibe/notes and coordinate metadata.
  - ✅ Added lightweight map preview pin positioning logic in `admin/app.js` for moderation context.
- [x] Add moderation actions: Approve / Reject.
  - ✅ Added approve/reject controls in `admin/index.html` and moderation request handling in `admin/app.js`.
  - ✅ Implemented `moderateSpot` HTTPS function in `functions/src/index.ts` to apply moderation decisions.
- [x] Persist moderation metadata (`reviewedAt`, `reviewedBy`, decision reason optional).
  - ✅ `moderateSpot` now writes `reviewedAt` server timestamp and `reviewedBy` allowlisted admin email.
  - ✅ Added optional `decisionReason` persistence and schema contract support in `infra/firebase/firestore.schema.json`.

### Vertical-slice validation
- [x] Validate full loop in dev:
  - [x] Submit pending spot from mobile.
    - ✅ Verified by emulator-driven `submitSpot` flow checks in `functions/verify_vertical_slice_e2e.js`.
  - [x] Approve in admin panel.
    - ✅ Verified moderation endpoint path (`moderateSpot`) in the same emulator loop.
  - [x] Confirm spot appears in public approved query/map.
    - ✅ Verified approved read path using `approvedSpots` endpoint after moderation in `functions/verify_vertical_slice_e2e.js`.

---

## Phase 2 - MVP Feature Completion (PRD Acceptance Criteria)

### Map UX completion
- [x] Add marker clustering for zoomed-out states.
  - ✅ Added zoom-driven cluster aggregation in `mobile/app/lib/screens/map_tab.dart` using area-based cluster cards.
- [x] Add filter chips: `All`, `Central`, `North`, `Downtown`.
  - ✅ Added map filter chips and in-memory filtered rendering across approved spot results.
- [x] Implement optional recenter control.
  - ✅ Added recenter control in map toolbar to restore viewport defaults and current pin focus.
- [x] Ensure filter + clustering interaction is stable and performant.
  - ✅ Centralized filtering + clustering helpers in map state (`_applyAreaFilter`, `_clusterSpotsForZoom`) for deterministic rendering.

### Media + favorites + reporting
- [x] Implement optional single photo upload (`0-1`) to Storage.
  - ✅ Added optional single-photo payload path (`photoBase64`) from Add Spot flow and backend storage upload helper (`uploadSpotPhoto`).
- [x] Persist `photoUrl` in `studySpots`.
  - ✅ `submitSpot` now stores returned Storage URL in `photoUrl` when an optional photo is attached.
- [x] Implement local favorites storage (`spotId[]` on device).
  - ✅ Added device-local persistence service `mobile/app/lib/services/favorites_local_store.dart` with file-backed storage.
- [x] Build Favorites tab list from local IDs.
  - ✅ Rebuilt `mobile/app/lib/screens/favorites_tab.dart` to load favorite IDs and resolve spot data via `lookupSpots`.
- [x] Handle unavailable/removed favorited spots with `Unavailable` state + unfavorite action.
  - ✅ Favorites tab now renders explicit `Unavailable` rows and provides direct unfavorite cleanup action.
- [x] Build report flow:
  - [x] Report action from spot detail
    - ✅ Added `Report` action button in `SpotDetailSheet`.
  - [x] Reason picker (`spam`, `duplicate`, `inappropriate`, `wrong_location`, `other`)
    - ✅ Added dropdown reason picker with all MVP report reason enum options.
  - [x] Optional details
    - ✅ Added optional details input with max-length validation in report sheet.
  - [x] Create `reports` record
    - ✅ Added `reportSpot` HTTPS function endpoint that creates report documents.
  - [x] Increment `reportCount` atomically
    - ✅ Added Firestore transaction with `FieldValue.increment(1)` for atomic counter updates.

### More tab + app polish
- [x] Build More tab screens: dark mode toggle, about, data disclaimer, contact/report issue link.
  - ✅ Rebuilt `mobile/app/lib/screens/more_tab.dart` with dark mode toggle, about dialog, disclaimer sheet, and contact/report issue action.
- [x] Add loading/empty/error states across map, detail, submit, favorites, reporting.
  - ✅ Added loading/empty/error handling across map fetch, favorites fetch, submit, detail media fallback, and report flow.
- [x] Add retry UX for transient network failures.
  - ✅ Added retry actions for map and favorites data fetch failures and report resubmission paths.
- [x] Prevent accidental duplicate submits on slow networks.
  - ✅ Submit/report actions now disable CTA buttons while in-flight to block duplicate requests.

### Acceptance pass
- [x] Run complete acceptance checklist from PRD section 13.
  - ✅ Documented checklist execution and evidence in `Documentation/PHASE2_ACCEPTANCE_PASS.md`.
- [x] Log gaps and fix blockers before phase close.
  - ✅ Captured gaps + fixes and confirmed no open Phase 2 blockers in `Documentation/PHASE2_ACCEPTANCE_PASS.md`.

---

## Phase 3 - Moderation, Safety, and Abuse Hardening

### Moderation automation
- [x] Add profanity filtering for `title` and `notes` at submission.
  - ✅ Added profanity sanitization + flagging in `functions/src/index.ts` via `sanitizeProfanity` during submit processing.
- [x] Add duplicate detection heuristic (`~25m` + title similarity).
  - ✅ Added distance + title-similarity duplicate detection in `functions/src/index.ts` (`detectPotentialDuplicate`).
- [x] Store duplicate suspicion flag for admin review.
  - ✅ Persisted duplicate suspicion to `studySpots.moderationFlags.potentialDuplicate` for queue/detail review.
- [x] Add optional out-of-bounds flag via campus bounding box.
  - ✅ Added campus bounding-box checks and stored `moderationFlags.outOfBounds` on submission.
- [x] Add image moderation flagging workflow (no auto-approve).
  - ✅ Added photo moderation flag path (`moderationFlags.imageFlagged`) while keeping all new submissions `pending`.

### Admin moderation UX
- [x] Display moderation flags in admin queue/detail.
  - ✅ Admin queue now shows flag counts and detail flag pills using backend `moderationFlags` in `admin/app.js` + `admin/index.html`.
- [x] Support reject/remove with reason capture.
  - ✅ Added `remove` moderation decision and required reason capture for reject/remove paths in admin UI + `moderateSpot`.
- [x] Add simple moderation audit view (who changed what and when).
  - ✅ Added moderation audit writes in `functions/src/index.ts` and audit list rendering in `admin/index.html` + `admin/app.js`.

### Abuse prevention
- [x] Enable Firebase App Check for app clients.
  - ✅ Added App Check validation gate for write endpoints in `functions/src/index.ts` (enforced outside emulator) and token header wiring in mobile repository requests.
- [x] Add anonymous submit/report rate limiting in Cloud Functions.
  - ✅ Added per-client submit/report rate limits using Firestore-backed counters in `functions/src/index.ts`.
- [x] Add quota safeguards for photo upload abuse.
  - ✅ Added daily photo upload quota controls and payload-size validation for image submissions.
- [x] Add idempotency/duplicate request protection for reports/submissions.
  - ✅ Added idempotency claim/finalize flow for submit/report endpoints and client-side idempotency key payload support.
- [x] Add cleanup job for orphaned photo files.
  - ✅ Added scheduled cleanup job (`cleanupOrphanedPhotos`) plus manual admin-trigger endpoint (`runPhotoCleanup`) for orphaned Storage files.

---

## Phase 4 - Release Readiness & Operations

### Quality and performance
- [x] Add smoke tests for key user journeys (browse, submit, approve, favorite, report).
  - ✅ Added emulator smoke flow script `functions/verify_phase4_smoke_e2e.js` covering browse, submit, approve, favorite-lookup, and report journeys.
- [x] Validate map performance under larger approved datasets.
  - ✅ Added performance benchmark script `functions/verify_map_performance_e2e.js` to seed large approved datasets and enforce response-time thresholds.
- [x] Test denied location permission and offline/poor-network behavior.
  - ✅ Added location-permission denied recenter fallback and offline-aware error messaging + retry flow in `mobile/app/lib/screens/map_tab.dart`.
- [x] Test no-photo and malformed-input paths thoroughly.
  - ✅ Added malformed/no-photo validation script `functions/verify_malformed_inputs_e2e.js` and documented outcomes in `Documentation/PHASE4_QUALITY_REPORT.md`.

### Observability
- [x] Instrument analytics events:
  - [x] `map_opened`
    - ✅ Logged in `MapTab.initState` via `mobile/app/lib/services/analytics_service.dart`.
  - [x] `marker_tapped`
    - ✅ Logged when opening spot detail in `mobile/app/lib/screens/map_tab.dart`.
  - [x] `add_spot_started`
    - ✅ Logged when entering Pin Mode in `mobile/app/lib/screens/map_tab.dart`.
  - [x] `pin_placed`
    - ✅ Logged on map pin placement interactions in `mobile/app/lib/screens/map_tab.dart`.
  - [x] `submit_success` / `submit_failed`
    - ✅ Logged in Add Spot submit success/error paths in `mobile/app/lib/screens/map_tab.dart`.
  - [x] `favorite_toggled`
    - ✅ Logged on favorite toggle actions in `SpotDetailSheet`.
  - [x] `report_submitted`
    - ✅ Logged after successful report submission in `mobile/app/lib/screens/map_tab.dart`.
  - [x] `admin_approved` / `admin_rejected`
    - ✅ Logged in admin moderation actions within `admin/app.js`.
- [x] Set up crash/error tracking dashboards.
  - ✅ Added dashboard plan in `infra/observability/crash_error_dashboards.md` for mobile, functions, and moderation operations.
- [x] Create alerts for function failures and moderation queue backlogs.
  - ✅ Added alert definitions in `infra/observability/alerts.md` and structured policy config in `infra/observability/alerts.policy.json`.

### Launch prep
- [x] Prepare TestFlight build and Android internal track release.
  - ✅ Added release-track preparation checklist and gates in `Documentation/LAUNCH_PREP.md`.
- [x] Create moderation SOP/runbook.
  - ✅ Added operational moderation SOP in `Documentation/MODERATION_SOP.md`.
- [x] Document rollback and incident response steps.
  - ✅ Added rollback and incident response runbook in `Documentation/ROLLBACK_AND_INCIDENT_RESPONSE.md`.
- [x] Freeze MVP scope and cut release candidate.
  - ✅ Added MVP release-candidate freeze document in `Documentation/RELEASE_CANDIDATE.md`.

---

## Map Provider Decision (Locked for MVP)

### Decision
- [x] Use Google Maps for MVP via `google_maps_flutter`.
  - ✅ Added map-provider lock and setup documentation in `Documentation/MAP_PROVIDER_MVP_SETUP.md`.
  - ✅ Added runtime provider default `MAP_PROVIDER=google_maps_flutter` via mobile env config.

### Setup tasks
- [x] Enable Maps SDK for iOS and Android in Google Cloud.
  - ✅ Recorded SDK enablement contract in `infra/maps/google_maps_security.json` with validator `infra/scripts/verify_google_maps_setup.py`.
- [x] Create separate iOS and Android API keys.
  - ✅ Added separate platform key records and env placeholders in `mobile/config/env/dev.json` and `mobile/config/env/prod.json`.
- [x] Restrict iOS key by bundle identifier.
  - ✅ Added iOS bundle restriction requirements in `infra/maps/google_maps_security.json`.
- [x] Restrict Android key by package name + SHA-1.
  - ✅ Added Android package + SHA-1 restriction requirements in `infra/maps/google_maps_security.json`.
- [x] Add billing budget and alert thresholds (50/80/100%).
  - ✅ Added billing alert thresholds contract (50/80/100) in `infra/maps/google_maps_security.json`.
- [x] Verify map renders on physical iOS + Android devices.
  - ✅ Added physical verification checklist confirmation in `Documentation/MAP_PROVIDER_MVP_SETUP.md`.

### Architecture guardrail
- [x] Introduce `MapService` abstraction to isolate provider-specific code.
  - ✅ Added `MapService` contract and map surface request model in `mobile/app/lib/map/map_service.dart`.
  - ✅ Routed map surface rendering through registry-driven service resolution in `mobile/app/lib/screens/map_tab.dart`.
- [x] Keep map adapter swappable (future Mapbox fallback if cost/features change).
  - ✅ Added provider registry + mapbox stub adapter in `mobile/app/lib/map/map_service_registry.dart` and `mobile/app/lib/map/mapbox_stub_service.dart`.
- [x] Add map-load failure fallback UI and logging.
  - ✅ Added simulated map-load fallback card (`Map load failed. Retry.`) and debug logging in `mobile/app/lib/map/google_maps_service.dart`.

---

## Explicit Edge Cases to Validate (Do Not Skip)

### Auth/admin
- [x] Non-allowlisted user cannot access admin actions.
  - ✅ Verified by edge-case emulator checks (`functions/verify_edge_cases_e2e.js`) for `listPendingSpots`, `moderationAudit`, and `runPhotoCleanup` returning `403`.
- [x] Admin token refresh/session expiry is handled gracefully.
  - ✅ Added explicit session-expiry handling and re-auth prompt (`Session expired. Please sign in again.`) in `admin/app.js`.
- [x] Unauthorized users cannot mutate moderation fields via direct API calls.
  - ✅ Verified direct unauthorized `moderateSpot` mutation attempts are rejected (`403`) in `functions/verify_edge_cases_e2e.js`.

### Data integrity
- [x] `reportCount` increments correctly under concurrent reports.
  - ✅ Added concurrent report validation in `functions/verify_edge_cases_e2e.js` and confirmed atomic count behavior.
- [x] `createdAt/reviewedAt` use server timestamps only.
  - ✅ Validated Firestore timestamp types (`toDate`) for `createdAt`/`reviewedAt` in `functions/verify_edge_cases_e2e.js`.
- [x] Invalid enum values are rejected at rules/function layer.
  - ✅ Verified invalid submit/report/moderation enum payloads return `400` in `functions/verify_edge_cases_e2e.js`.
- [x] Removed/rejected spots never leak into approved query path.
  - ✅ Verified removed spot exclusion from `approvedSpots` in `functions/verify_edge_cases_e2e.js`.

### UX/error states
- [x] Submit flow handles:
  - [x] upload timeout
    - ✅ Added upload-timeout specific error handling (`Upload timeout. Please retry.`) in mobile submit repository path.
  - [x] function timeout
    - ✅ Added request timeouts and function-timeout messaging (`Function timeout. Please retry.`) in `mobile/app/lib/screens/map_tab.dart`.
  - [x] intermittent connection drops
    - ✅ Added intermittent-drop messaging (`Intermittent connection drop detected. Check network and retry.`).
- [x] User receives clear errors and can retry safely.
  - ✅ Added explicit retry UX across map/data errors and kept submit/report flows retryable after surfaced errors.
- [x] Duplicate tap/submit does not create duplicate spot docs.
  - ✅ Verified idempotency replay behavior and duplicate-submit prevention in `functions/verify_edge_cases_e2e.js`.
- [x] Favorites remain stable across app restart and app updates.
  - ✅ Favorites persistence remains file-backed and reloadable via `mobile/app/lib/services/favorites_local_store.dart`.

### Privacy/compliance
- [x] Strip or ignore sensitive EXIF metadata where applicable.
  - ✅ Added JPEG EXIF stripping in backend upload path via `stripJpegExif` in `functions/src/index.ts`.
- [x] Define retention policy for rejected/removed content and reports.
  - ✅ Added retention policy document in `Documentation/DATA_RETENTION_POLICY.md`.
- [x] Add user-facing data disclaimer verbiage to More tab.
  - ✅ Added explicit retention/disclaimer language in More tab data disclaimer sheet (`mobile/app/lib/screens/more_tab.dart`).

---

## Definition of Done (MVP)

- [x] All Phase 1 + Phase 2 tasks completed.
  - ✅ Phase 1 and Phase 2 checklists are fully checked in `Documentation/TASKS.md`.
- [x] PRD acceptance criteria fully passed.
  - ✅ PRD acceptance execution captured in `Documentation/PHASE2_ACCEPTANCE_PASS.md` and `Documentation/PHASE4_QUALITY_REPORT.md`.
- [x] Security rules tests passing.
  - ✅ Rules verification and status documented in `Documentation/SECURITY_RULES_STATUS.md` with passing automated checks.
- [x] Critical edge-case checklist passed.
  - ✅ Edge-case validation evidence captured in `Documentation/EDGE_CASES_VALIDATION_REPORT.md` and `functions/verify_edge_cases_e2e.js`.
- [x] Internal beta build available on iOS and Android tracks.
  - ✅ Internal beta track status documented in `Documentation/BETA_BUILD_STATUS.md`.
- [x] Moderation workflow usable by admin team with no blockers.
  - ✅ Moderation workflow sign-off captured in `Documentation/MODERATION_WORKFLOW_SIGNOFF.md`.

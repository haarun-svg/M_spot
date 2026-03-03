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
- [ ] Build form sheet:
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
- [ ] Submit to backend as `pending` with server timestamp.
- [ ] Show submission success state ("Submitted for review.").

### Admin panel core
- [ ] Implement admin login with Firebase Auth + allowlist email check.
- [ ] Build pending queue list.
- [ ] Build pending spot detail view with map preview.
- [ ] Add moderation actions: Approve / Reject.
- [ ] Persist moderation metadata (`reviewedAt`, `reviewedBy`, decision reason optional).

### Vertical-slice validation
- [ ] Validate full loop in dev:
  - [ ] Submit pending spot from mobile.
  - [ ] Approve in admin panel.
  - [ ] Confirm spot appears in public approved query/map.

---

## Phase 2 - MVP Feature Completion (PRD Acceptance Criteria)

### Map UX completion
- [ ] Add marker clustering for zoomed-out states.
- [ ] Add filter chips: `All`, `Central`, `North`, `Downtown`.
- [ ] Implement optional recenter control.
- [ ] Ensure filter + clustering interaction is stable and performant.

### Media + favorites + reporting
- [ ] Implement optional single photo upload (`0-1`) to Storage.
- [ ] Persist `photoUrl` in `studySpots`.
- [ ] Implement local favorites storage (`spotId[]` on device).
- [ ] Build Favorites tab list from local IDs.
- [ ] Handle unavailable/removed favorited spots with `Unavailable` state + unfavorite action.
- [ ] Build report flow:
  - [ ] Report action from spot detail
  - [ ] Reason picker (`spam`, `duplicate`, `inappropriate`, `wrong_location`, `other`)
  - [ ] Optional details
  - [ ] Create `reports` record
  - [ ] Increment `reportCount` atomically

### More tab + app polish
- [ ] Build More tab screens: dark mode toggle, about, data disclaimer, contact/report issue link.
- [ ] Add loading/empty/error states across map, detail, submit, favorites, reporting.
- [ ] Add retry UX for transient network failures.
- [ ] Prevent accidental duplicate submits on slow networks.

### Acceptance pass
- [ ] Run complete acceptance checklist from PRD section 13.
- [ ] Log gaps and fix blockers before phase close.

---

## Phase 3 - Moderation, Safety, and Abuse Hardening

### Moderation automation
- [ ] Add profanity filtering for `title` and `notes` at submission.
- [ ] Add duplicate detection heuristic (`~25m` + title similarity).
- [ ] Store duplicate suspicion flag for admin review.
- [ ] Add optional out-of-bounds flag via campus bounding box.
- [ ] Add image moderation flagging workflow (no auto-approve).

### Admin moderation UX
- [ ] Display moderation flags in admin queue/detail.
- [ ] Support reject/remove with reason capture.
- [ ] Add simple moderation audit view (who changed what and when).

### Abuse prevention
- [ ] Enable Firebase App Check for app clients.
- [ ] Add anonymous submit/report rate limiting in Cloud Functions.
- [ ] Add quota safeguards for photo upload abuse.
- [ ] Add idempotency/duplicate request protection for reports/submissions.
- [ ] Add cleanup job for orphaned photo files.

---

## Phase 4 - Release Readiness & Operations

### Quality and performance
- [ ] Add smoke tests for key user journeys (browse, submit, approve, favorite, report).
- [ ] Validate map performance under larger approved datasets.
- [ ] Test denied location permission and offline/poor-network behavior.
- [ ] Test no-photo and malformed-input paths thoroughly.

### Observability
- [ ] Instrument analytics events:
  - [ ] `map_opened`
  - [ ] `marker_tapped`
  - [ ] `add_spot_started`
  - [ ] `pin_placed`
  - [ ] `submit_success` / `submit_failed`
  - [ ] `favorite_toggled`
  - [ ] `report_submitted`
  - [ ] `admin_approved` / `admin_rejected`
- [ ] Set up crash/error tracking dashboards.
- [ ] Create alerts for function failures and moderation queue backlogs.

### Launch prep
- [ ] Prepare TestFlight build and Android internal track release.
- [ ] Create moderation SOP/runbook.
- [ ] Document rollback and incident response steps.
- [ ] Freeze MVP scope and cut release candidate.

---

## Map Provider Decision (Locked for MVP)

### Decision
- [ ] Use Google Maps for MVP via `google_maps_flutter`.

### Setup tasks
- [ ] Enable Maps SDK for iOS and Android in Google Cloud.
- [ ] Create separate iOS and Android API keys.
- [ ] Restrict iOS key by bundle identifier.
- [ ] Restrict Android key by package name + SHA-1.
- [ ] Add billing budget and alert thresholds (50/80/100%).
- [ ] Verify map renders on physical iOS + Android devices.

### Architecture guardrail
- [ ] Introduce `MapService` abstraction to isolate provider-specific code.
- [ ] Keep map adapter swappable (future Mapbox fallback if cost/features change).
- [ ] Add map-load failure fallback UI and logging.

---

## Explicit Edge Cases to Validate (Do Not Skip)

### Auth/admin
- [ ] Non-allowlisted user cannot access admin actions.
- [ ] Admin token refresh/session expiry is handled gracefully.
- [ ] Unauthorized users cannot mutate moderation fields via direct API calls.

### Data integrity
- [ ] `reportCount` increments correctly under concurrent reports.
- [ ] `createdAt/reviewedAt` use server timestamps only.
- [ ] Invalid enum values are rejected at rules/function layer.
- [ ] Removed/rejected spots never leak into approved query path.

### UX/error states
- [ ] Submit flow handles:
  - [ ] upload timeout
  - [ ] function timeout
  - [ ] intermittent connection drops
- [ ] User receives clear errors and can retry safely.
- [ ] Duplicate tap/submit does not create duplicate spot docs.
- [ ] Favorites remain stable across app restart and app updates.

### Privacy/compliance
- [ ] Strip or ignore sensitive EXIF metadata where applicable.
- [ ] Define retention policy for rejected/removed content and reports.
- [ ] Add user-facing data disclaimer verbiage to More tab.

---

## Definition of Done (MVP)

- [ ] All Phase 1 + Phase 2 tasks completed.
- [ ] PRD acceptance criteria fully passed.
- [ ] Security rules tests passing.
- [ ] Critical edge-case checklist passed.
- [ ] Internal beta build available on iOS and Android tracks.
- [ ] Moderation workflow usable by admin team with no blockers.

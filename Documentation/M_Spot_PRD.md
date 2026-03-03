# PRD v1.0 — Mspot (UMich Study Spot Finder)

## 1. Overview
**Product:** **Mspot**  
**Platforms:** iOS + Android  
**Tech:** Flutter (single codebase), Firebase backend (Firestore + Storage + Cloud Functions)  
**Timeline:** MVP in **2 weeks**  
**Success metric:** **100 approved pins** live

## 2. Problem
UMich students need a simple, map-first way to discover and share study spots across **Central Campus**, **North Campus**, and **Downtown Ann Arbor**, without login or heavy social features.

## 3. Goals
- Map-first UI with minimal controls (like MBUS).
- Add a study spot in < 30 seconds.
- No-login usage; favorites saved locally.
- Spots are **pending** until approved by admins.
- Reporting + basic content moderation (profanity + image moderation).
- Clustering on zoom-out.

## 4. Non-goals (v1)
- Editing submitted spots (no edit flow)
- Comments, likes, profiles, feeds
- Cross-device favorites sync

## 5. Primary user flows

### 5.1 Browse spots
1. User opens app → sees map centered on UMich area.
2. Pins displayed (approved only) with clustering.
3. User taps pin → spot detail bottom sheet.

### 5.2 Add a spot (pending approval)
1. Tap **Add Spot** FAB.
2. App enters **Pin Mode**:
   - User taps map to place pin (drag to adjust).
3. Form sheet opens:
   - Title (required)
   - Tags (multi-select)
   - Vibe/Crowdedness (single-select)
   - Optional notes (<= 240 chars)
   - Optional photo upload (0–1)
4. Submit → stored as **PENDING**.
5. User sees confirmation: “Submitted for review.”

### 5.3 Favorite a spot (local only)
- On spot detail → tap heart/save → stored locally on device.

### 5.4 Report a spot
- On spot detail → Report → choose reason → submits report.
- Spot remains visible unless removed by admin.

---

## 6. Navigation & IA
Bottom tabs:
1) **Map**
2) **Favorites**
3) **More**

No search in MVP.

---

## 7. Screens & requirements

### 7.1 Map tab
**Components**
- Full screen map
- Clustered markers
- Filter chips: **All / Central / North / Downtown**
- FAB: **Add Spot**
- Optional “recenter” button

**Behavior**
- Show only **APPROVED** spots.
- Markers cluster when zoomed out.
- Filter chips filter marker dataset by `area`.

### 7.2 Spot detail (bottom sheet)
**Show**
- Title
- Area badge (Central/North/Downtown)
- Tags
- Vibe/Crowdedness badge
- Notes (if present)
- Photo (if present)
- Buttons: **Favorite**, **Share**, **Report**

### 7.3 Add Spot flow
**Pin Mode**
- Tap to place pin
- Drag pin to adjust
- “Next” button opens form sheet

**Form fields**
- Title (required; 2–60 chars)
- Tags (0–8)
- Vibe (required): Low-key / Moderate / Crowded
- Notes (optional; max 240)
- Photo (optional; 1)

**Validation**
- Title required
- Vibe required
- Tags optional
- Notes optional

### 7.4 Favorites tab
- List view of favorited spots (from locally stored IDs)
- If a favorited spot was removed, show “Unavailable” and allow unfavorite.

### 7.5 More tab
- Dark mode toggle (app-level theme)
- About
- Data disclaimer
- Contact/report issue link

---

## 8. Data model

### Firestore: `studySpots` (collection)
Document fields:
- `id` (string, doc id)
- `title` (string)
- `lat` (number)
- `lng` (number)
- `area` (enum: `central` | `north` | `downtown`)
- `tags` (array<string>)
- `vibe` (enum: `low_key` | `moderate` | `crowded`)
- `notes` (string, optional)
- `photoUrl` (string, optional)
- `status` (enum: `pending` | `approved` | `rejected` | `removed`)
- `createdAt` (timestamp)
- `reviewedAt` (timestamp, optional)
- `reviewedBy` (string, optional)
- `dedupeKey` (string) // generated server-side
- `reportCount` (number, default 0)

### Firestore: `reports` (collection)
- `id`
- `spotId`
- `reason` (enum: spam | duplicate | inappropriate | wrong_location | other)
- `details` (string optional)
- `createdAt`

### Firebase Storage
- `spotPhotos/{spotId}/{uuid}.jpg`

### Local storage (device)
- `favorites`: array of `spotId`

---

## 9. Business rules

### 9.1 Approval
- Users can submit spots → always `pending`.
- Only admins can set `approved`, `rejected`, `removed`.

### 9.2 Geographic scope
- App is “UMich + downtown AA”.
- Submissions can be anywhere, but admin will reject out-of-scope.
- (Optional safeguard) Cloud Function flags as “out of bounds” if outside bounding box.

### 9.3 Duplicate handling
- On submission:
  - compute proximity to existing approved/pending spots
  - if within ~25m and title similarity high → mark as `pending` but add internal `potentialDuplicate=true` flag for admin review (or auto-reject if you want strict)
- Admin can reject as duplicate.

### 9.4 Content moderation
- Profanity filter on `title` and `notes` at submission time.
- Image moderation:
  - If flagged → keep `pending` and label for admin review (don’t auto-approve anyway).

---

## 10. APIs / Backend services (Firebase)

### Client reads
- `GET approved spots`: Firestore query `studySpots where status == approved` + optional area filter.

### Client writes
- `POST submit spot`:
  - Create doc in `studySpots` with `pending`
  - If photo attached → upload to Storage then store `photoUrl`
  - Cloud Function computes `dedupeKey`, flags duplicates/out-of-bounds, runs text moderation.

- `POST report spot`:
  - Create doc in `reports`
  - Increment `studySpots/{spotId}.reportCount`

### Admin actions (web panel)
- List `pending` spots
- View spot details + map preview
- Approve / Reject with reason
- Remove spot
- See “flags” (duplicate suspect, out-of-bounds, moderation flagged)

**Admin auth:** Firebase Auth with allowlist emails (only your team).

---

## 11. Security rules (high level)
- Anyone can read `approved` spots.
- Anyone can create `pending` spots and create `reports`.
- Only admins can update `status`, `reviewedAt`, `reviewedBy`, or delete/remove.

---

## 12. MVP delivery plan (2 weeks)

### Week 1 — Core app + backend
- Flutter app scaffold + bottom tabs
- Map view + clustering + filters
- Spot detail bottom sheet
- Firebase setup (Firestore, Storage, Auth)
- Submit spot flow (pin mode + form + pending write)
- Favorites local storage
- Basic admin web panel (pending list + approve/reject)

### Week 2 — Moderation + polish + release readiness
- Profanity filter + moderation flags (Cloud Functions)
- Report flow
- Duplicate detection flagging
- Dark mode + More tab
- QA: edge cases (no photo, slow network, denied location)
- TestFlight + Android internal track builds

---

## 13. Acceptance criteria
- User can browse approved spots on map with clusters.
- User can filter by Central/North/Downtown.
- User can submit a spot (stored pending).
- Admin can approve/reject; approved spot appears for all users.
- User can favorite/unfavorite; persists locally across app restarts.
- User can report a spot; report stored + reportCount increments.
- Basic text moderation runs at submission.
- App supports dark mode toggle.

---

## 14. Defaults locked (unless changed later)
- Admin panel: **web**
- Image moderation: **flag for review**
- Duplicate rule: **~25m + title similarity**
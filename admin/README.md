# MSpot admin login

This folder contains the initial admin login gate for moderation tools.

## What is implemented

- Firebase Auth sign-in form (email + password)
- Allowlist email check before granting admin access
- Sign out flow
- Pending queue list for spots with `status == pending`
- Pending spot detail panel with map preview + moderation flags
- Moderation actions (Approve / Reject / Remove) with decision reason capture
- Moderation audit panel (who changed what and when)
- Moderation writes include `reviewedAt`, `reviewedBy`, and optional `decisionReason`

## Local setup

1. Copy `admin/firebase_config.example.js` to `admin/firebase_config.local.js`.
2. Fill in your Firebase web app config values.
3. Keep `window.MSPOT_ADMIN_USE_EMULATORS = true` for local emulator development.
4. Add your admin email to `infra/firebase/admin_allowlist.txt`.
5. Serve the repo from a local web server and open `/admin/index.html`.

## Notes

- If `window.MSPOT_ADMIN_ALLOWLIST` is set in local config, that list is used.
- Otherwise the app reads `infra/firebase/admin_allowlist.txt`.

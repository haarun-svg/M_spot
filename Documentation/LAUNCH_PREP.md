# Launch Preparation Checklist

## TestFlight and Android internal track

- iOS
  - Build Flutter iOS release bundle (`flutter build ipa`).
  - Upload to App Store Connect TestFlight.
  - Assign internal tester group and smoke-test checklist.
- Android
  - Build release app bundle (`flutter build appbundle`).
  - Upload to Google Play internal testing track.
  - Assign internal tester group and verify rollout notes.

## Release gates

- CI green for mobile/admin/functions.
- Smoke and hardening emulator checks passing.
- Pending moderation queue below launch threshold.
- Observability dashboards + alerts configured.

## Go/no-go meeting inputs

- Release candidate commit hash.
- Known issues list (must be non-blocking).
- Rollback owner + on-call confirmation.

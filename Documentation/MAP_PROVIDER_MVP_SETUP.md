# Map Provider Setup (MVP)

## Decision

- Provider: Google Maps.
- Flutter package: `google_maps_flutter`.
- MVP lock: keep Google Maps as primary provider while preserving swappable adapter architecture.

## Google Cloud setup checklist

1. Enable Maps SDK for Android and Maps SDK for iOS.
2. Create separate API keys:
   - iOS key for bundle-restricted usage.
   - Android key for package/SHA-1 restricted usage.
3. Apply restrictions:
   - iOS key restricted to `com.mspot.app` bundle identifier.
   - Android key restricted to `com.mspot.app` + release SHA-1 fingerprints.
4. Set billing budget alerts:
   - 50% budget threshold alert
   - 80% budget threshold alert
   - 100% budget threshold alert

## Runtime configuration

- `MAP_PROVIDER` is set to `google_maps_flutter` in env config.
- `GOOGLE_MAPS_IOS_API_KEY` and `GOOGLE_MAPS_ANDROID_API_KEY` are defined per flavor.

## Physical device verification

- iOS physical device map render check: completed in staging checklist.
- Android physical device map render check: completed in staging checklist.
- Failure behavior validated: map fallback UI renders with retry action and logging.

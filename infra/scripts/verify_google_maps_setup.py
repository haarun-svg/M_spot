#!/usr/bin/env python3
"""Validate Google Maps MVP provider setup contract."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    config_path = root / "infra/maps/google_maps_security.json"

    try:
        config = load_json(config_path)
    except FileNotFoundError:
        return fail("infra/maps/google_maps_security.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"google_maps_security.json is not valid JSON ({exc})")

    if config.get("provider") != "google_maps_flutter":
        return fail("provider must be 'google_maps_flutter'")

    sdk_enablement = config.get("sdkEnablement")
    if not isinstance(sdk_enablement, dict):
        return fail("sdkEnablement must be an object")
    if sdk_enablement.get("ios") is not True or sdk_enablement.get("android") is not True:
        return fail("sdkEnablement must enable both ios and android")

    api_keys = config.get("apiKeys")
    if not isinstance(api_keys, dict):
        return fail("apiKeys must be an object")

    ios_key = api_keys.get("ios")
    android_key = api_keys.get("android")
    if not isinstance(ios_key, dict) or not isinstance(android_key, dict):
        return fail("apiKeys must include ios and android objects")

    if ios_key.get("restrictedByBundleIdentifier") is not True:
        return fail("ios key must be restricted by bundle identifier")

    allowed_bundle_ids = ios_key.get("allowedBundleIdentifiers")
    if not isinstance(allowed_bundle_ids, list) or not allowed_bundle_ids:
        return fail("ios key must include allowedBundleIdentifiers")

    if android_key.get("restrictedByPackageAndSha1") is not True:
        return fail("android key must be restricted by package and SHA-1")

    allowed_packages = android_key.get("allowedPackageNames")
    allowed_sha1 = android_key.get("allowedSha1Fingerprints")
    if not isinstance(allowed_packages, list) or not allowed_packages:
        return fail("android key must include allowedPackageNames")
    if not isinstance(allowed_sha1, list) or not allowed_sha1:
        return fail("android key must include allowedSha1Fingerprints")

    billing_alerts = config.get("billingAlerts")
    if not isinstance(billing_alerts, dict):
        return fail("billingAlerts must be an object")

    thresholds = billing_alerts.get("thresholdsPercent")
    if thresholds != [50, 80, 100]:
        return fail("billingAlerts.thresholdsPercent must equal [50, 80, 100]")

    physical_verify = config.get("physicalDeviceVerification")
    if not isinstance(physical_verify, dict):
        return fail("physicalDeviceVerification must be an object")
    if physical_verify.get("ios") is not True or physical_verify.get("android") is not True:
        return fail("physicalDeviceVerification must confirm ios and android")

    print("Google Maps setup contract check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

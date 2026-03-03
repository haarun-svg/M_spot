#!/usr/bin/env python3
"""Validate shared enum constants used across MSpot surfaces."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    enums_path = root / "infra/shared_enums.json"

    if not enums_path.exists():
        return fail("infra/shared_enums.json is missing")

    try:
        payload = json.loads(enums_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return fail(f"infra/shared_enums.json is not valid JSON ({exc})")

    expected = {
        "area": ["central", "north", "downtown"],
        "vibe": ["low_key", "moderate", "crowded"],
        "status": ["pending", "approved", "rejected", "removed"],
        "reportReason": [
            "spam",
            "duplicate",
            "inappropriate",
            "wrong_location",
            "other",
        ],
    }

    if not isinstance(payload, dict):
        return fail("infra/shared_enums.json must be a JSON object")

    for key, values in expected.items():
        actual = payload.get(key)
        if actual != values:
            return fail(f"{key} values do not match expected canonical enum list")

    print("Shared enum contract check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

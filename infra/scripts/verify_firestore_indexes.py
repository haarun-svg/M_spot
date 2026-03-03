#!/usr/bin/env python3
"""Validate required Firestore index coverage for MSpot MVP queries."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def normalize_fields(index: dict) -> tuple[tuple[str, str], ...]:
    fields = index.get("fields")
    if not isinstance(fields, list):
        return tuple()

    normalized: list[tuple[str, str]] = []
    for field in fields:
        if not isinstance(field, dict):
            return tuple()

        field_path = field.get("fieldPath")
        direction = field.get("order")
        if not isinstance(field_path, str) or not isinstance(direction, str):
            return tuple()

        normalized.append((field_path, direction))

    return tuple(normalized)


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    indexes_path = root / "infra/firebase/firestore.indexes.json"

    try:
        payload = json.loads(indexes_path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return fail("infra/firebase/firestore.indexes.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/firebase/firestore.indexes.json is not valid JSON ({exc})")

    indexes = payload.get("indexes")
    if not isinstance(indexes, list):
        return fail("firestore indexes config must include an 'indexes' list")

    discovered = set()
    for index in indexes:
        if not isinstance(index, dict):
            continue

        if index.get("collectionGroup") != "studySpots":
            continue

        if index.get("queryScope") != "COLLECTION":
            continue

        discovered.add(normalize_fields(index))

    required = {
        (
            ("status", "ASCENDING"),
            ("createdAt", "DESCENDING"),
        ),
        (
            ("status", "ASCENDING"),
            ("area", "ASCENDING"),
            ("createdAt", "DESCENDING"),
        ),
        (
            ("status", "ASCENDING"),
            ("reportCount", "DESCENDING"),
            ("createdAt", "DESCENDING"),
        ),
        (
            ("status", "ASCENDING"),
            ("reviewedAt", "DESCENDING"),
        ),
    }

    missing = required - discovered
    if missing:
        return fail(f"missing required studySpots indexes: {sorted(missing)}")

    print("Firestore index coverage check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

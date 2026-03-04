#!/usr/bin/env python3
"""Validate canonical Firestore schema contract for MSpot."""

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
    schema_path = root / "infra/firebase/firestore.schema.json"
    enums_path = root / "infra/shared_enums.json"

    try:
        schema = load_json(schema_path)
    except FileNotFoundError:
        return fail("infra/firebase/firestore.schema.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/firebase/firestore.schema.json is not valid JSON ({exc})")

    try:
        enums = load_json(enums_path)
    except FileNotFoundError:
        return fail("infra/shared_enums.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/shared_enums.json is not valid JSON ({exc})")

    collections = schema.get("collections")
    if not isinstance(collections, dict):
        return fail("schema must include a 'collections' object")

    required_collections = {"studySpots", "reports", "moderationAudit"}
    if set(collections.keys()) != required_collections:
        return fail(
            "schema collections must be exactly: studySpots, reports, moderationAudit"
        )

    required_fields = {
        "studySpots": {
            "title",
            "lat",
            "lng",
            "area",
            "tags",
            "vibe",
            "status",
            "createdAt",
            "dedupeKey",
            "reportCount",
        },
        "reports": {"spotId", "reason", "createdAt"},
        "moderationAudit": {
            "spotId",
            "actorEmail",
            "decision",
            "previousStatus",
            "nextStatus",
            "createdAt",
        },
    }

    optional_fields = {
        "studySpots": {
            "notes",
            "photoUrl",
            "reviewedAt",
            "reviewedBy",
            "decisionReason",
            "moderationFlags",
        },
        "reports": {"details", "clientIdentity"},
        "moderationAudit": {"decisionReason"},
    }

    for collection_name, collection in collections.items():
        if not isinstance(collection, dict):
            return fail(f"{collection_name} must be an object")

        required = collection.get("required")
        optional = collection.get("optional")
        if not isinstance(required, dict) or not isinstance(optional, dict):
            return fail(f"{collection_name} must include required/optional objects")

        if set(required.keys()) != required_fields[collection_name]:
            return fail(f"{collection_name}.required fields do not match contract")

        if set(optional.keys()) != optional_fields[collection_name]:
            return fail(f"{collection_name}.optional fields do not match contract")

    enum_sources = {
        "studySpots.required.area": "area",
        "studySpots.required.vibe": "vibe",
        "studySpots.required.status": "status",
        "reports.required.reason": "reportReason",
        "moderationAudit.required.previousStatus": "status",
        "moderationAudit.required.nextStatus": "status",
    }

    for key_path, enum_key in enum_sources.items():
        collection_name, _, field_name = key_path.split(".")
        field = collections[collection_name]["required"][field_name]
        expected_source = f"shared_enums.{enum_key}"

        if field.get("type") != "enum":
            return fail(f"{key_path} must be type=enum")

        if field.get("source") != expected_source:
            return fail(f"{key_path} must reference {expected_source}")

        if not isinstance(enums.get(enum_key), list) or not enums[enum_key]:
            return fail(f"shared_enums.{enum_key} must be a non-empty list")

    print("Firestore schema contract check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

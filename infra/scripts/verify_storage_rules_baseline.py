#!/usr/bin/env python3
"""Verify baseline Firebase Storage rules for study spot photo uploads."""

from __future__ import annotations

import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    rules_path = root / "infra/firebase/storage.rules"

    try:
        rules_text = rules_path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return fail("infra/firebase/storage.rules is missing")

    required_snippets = [
        "match /spotPhotos/{spotId}/{photoFilename}",
        "allow read: if true;",
        "allow create: if isSpotPhotoUpload()",
        "request.resource.size <= 5 * 1024 * 1024",
        "request.resource.contentType.matches('image/.*')",
        "spotId.matches('^[A-Za-z0-9_-]{6,80}$')",
        "photoFilename.matches('^[A-Za-z0-9_-]{8,120}\\\\.jpg$')",
        "allow update, delete: if false;",
        "allow read, write: if false;",
    ]

    missing = [snippet for snippet in required_snippets if snippet not in rules_text]
    if missing:
        return fail(f"storage.rules missing expected rules snippets: {missing}")

    print("Storage baseline rules check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

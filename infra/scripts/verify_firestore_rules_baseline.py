#!/usr/bin/env python3
"""Verify baseline Firestore rules for public submissions and reports."""

from __future__ import annotations

import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    rules_path = root / "infra/firebase/firestore.rules"

    try:
        rules_text = rules_path.read_text(encoding="utf-8")
    except FileNotFoundError:
        return fail("infra/firebase/firestore.rules is missing")

    required_snippets = [
        "allow read: if resource.data.status == 'approved';",
        "allow create: if isPendingStudySpotCreate();",
        "request.resource.data.status == 'pending'",
        "request.auth != null && request.auth.token.admin == true",
        "allow update: if isAdminModerationUpdate();",
        "request.resource.data.diff(resource.data).changedKeys().hasOnly([",
        "request.resource.data.status in ['approved', 'rejected', 'removed']",
        "allow create: if isReportCreate();",
        "request.resource.data.reason in ['spam', 'duplicate', 'inappropriate', 'wrong_location', 'other']",
        "allow read, update, delete: if false;",
        "allow delete: if false;",
    ]

    missing = [snippet for snippet in required_snippets if snippet not in rules_text]
    if missing:
        return fail(f"firestore.rules missing expected rules snippets: {missing}")

    print("Firestore baseline rules check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Validate Firebase project aliases required by MSpot."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    firebaserc_path = root / ".firebaserc"

    if not firebaserc_path.exists():
        return fail(".firebaserc is missing")

    try:
        config = json.loads(firebaserc_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return fail(f".firebaserc is not valid JSON ({exc})")

    projects = config.get("projects")
    if not isinstance(projects, dict):
        return fail(".firebaserc must include an object at projects")

    required_aliases = {
        "dev": "mspot-dev",
        "prod": "mspot-prod",
    }

    for alias, expected_project in required_aliases.items():
        project_id = projects.get(alias)
        if not isinstance(project_id, str) or not project_id.strip():
            return fail(f"Missing project alias '{alias}'")
        if project_id != expected_project:
            return fail(
                f"Alias '{alias}' should map to '{expected_project}', got '{project_id}'"
            )

    print("Firebase setup check passed: dev/prod aliases are configured")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Validate the baseline admin scaffold used in CI."""

from __future__ import annotations

import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    admin_dir = root / "admin"
    marker_file = admin_dir / ".gitkeep"

    if not admin_dir.exists() or not admin_dir.is_dir():
        return fail("admin directory is missing")

    if not marker_file.exists():
        return fail("admin/.gitkeep is missing")

    print("Admin scaffold check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

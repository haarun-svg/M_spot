#!/usr/bin/env python3
"""Validate CI workflow includes lint/test/build for all MVP targets."""

from __future__ import annotations

import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    workflow_path = root / ".github/workflows/ci.yml"

    if not workflow_path.exists():
        return fail(".github/workflows/ci.yml is missing")

    content = workflow_path.read_text(encoding="utf-8")

    required_job_headers = [
        "mobile:",
        "admin:",
        "functions:",
    ]
    for header in required_job_headers:
        if header not in content:
            return fail(f"Missing CI job '{header[:-1]}'")

    required_steps = [
        "- name: Lint",
        "- name: Test",
        "- name: Build",
    ]
    for step in required_steps:
        if content.count(step) < 3:
            return fail(f"Expected lint/test/build step in each job: {step}")

    print("CI pipeline config check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

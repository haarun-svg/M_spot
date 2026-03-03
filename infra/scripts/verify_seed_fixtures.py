#!/usr/bin/env python3
"""Validate development seed fixtures for study spots and reports."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def valid_timestamp(value: object) -> bool:
    return isinstance(value, str) and value.endswith("Z") and "T" in value


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    fixtures_path = root / "infra/firebase/dev_seed.fixtures.json"
    enums_path = root / "infra/shared_enums.json"

    try:
        fixtures = load_json(fixtures_path)
    except FileNotFoundError:
        return fail("infra/firebase/dev_seed.fixtures.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/firebase/dev_seed.fixtures.json is not valid JSON ({exc})")

    try:
        enums = load_json(enums_path)
    except FileNotFoundError:
        return fail("infra/shared_enums.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/shared_enums.json is not valid JSON ({exc})")

    spots = fixtures.get("studySpots")
    reports = fixtures.get("reports")
    if not isinstance(spots, list) or not spots:
        return fail("studySpots fixtures must be a non-empty list")
    if not isinstance(reports, list) or not reports:
        return fail("reports fixtures must be a non-empty list")

    allowed_areas = set(enums.get("area", []))
    allowed_vibes = set(enums.get("vibe", []))
    allowed_statuses = set(enums.get("status", []))
    allowed_reasons = set(enums.get("reportReason", []))

    seen_spot_ids: set[str] = set()
    present_statuses: set[str] = set()

    for index, spot in enumerate(spots, start=1):
        if not isinstance(spot, dict):
            return fail(f"studySpots[{index}] must be an object")

        spot_id = spot.get("id")
        title = spot.get("title")
        tags = spot.get("tags")
        status = spot.get("status")

        if not isinstance(spot_id, str) or not spot_id:
            return fail(f"studySpots[{index}].id must be a non-empty string")
        if spot_id in seen_spot_ids:
            return fail(f"duplicate studySpots id found: {spot_id}")
        seen_spot_ids.add(spot_id)

        if not isinstance(title, str) or not (2 <= len(title) <= 60):
            return fail(f"studySpots[{index}].title must be 2-60 chars")

        lat = spot.get("lat")
        lng = spot.get("lng")
        if not isinstance(lat, (int, float)) or lat < -90 or lat > 90:
            return fail(f"studySpots[{index}].lat must be between -90 and 90")
        if not isinstance(lng, (int, float)) or lng < -180 or lng > 180:
            return fail(f"studySpots[{index}].lng must be between -180 and 180")

        if spot.get("area") not in allowed_areas:
            return fail(f"studySpots[{index}].area must be one of {sorted(allowed_areas)}")
        if spot.get("vibe") not in allowed_vibes:
            return fail(f"studySpots[{index}].vibe must be one of {sorted(allowed_vibes)}")
        if not isinstance(status, str) or status not in allowed_statuses:
            return fail(f"studySpots[{index}].status must be one of {sorted(allowed_statuses)}")
        present_statuses.add(status)

        if not isinstance(tags, list) or len(tags) > 8 or not all(isinstance(tag, str) for tag in tags):
            return fail(f"studySpots[{index}].tags must be an array<string> with <= 8 items")

        if "notes" in spot:
            notes = spot["notes"]
            if not isinstance(notes, str) or len(notes) > 240:
                return fail(f"studySpots[{index}].notes must be <= 240 chars")

        if "photoUrl" in spot and not isinstance(spot["photoUrl"], str):
            return fail(f"studySpots[{index}].photoUrl must be a string when provided")

        if not valid_timestamp(spot.get("createdAt")):
            return fail(f"studySpots[{index}].createdAt must be an ISO-8601 UTC string")

        if status in {"approved", "rejected", "removed"}:
            if "reviewedAt" in spot and not valid_timestamp(spot["reviewedAt"]):
                return fail(f"studySpots[{index}].reviewedAt must be an ISO-8601 UTC string")
            if "reviewedBy" in spot and not isinstance(spot["reviewedBy"], str):
                return fail(f"studySpots[{index}].reviewedBy must be a string")

        if not isinstance(spot.get("dedupeKey"), str) or not spot["dedupeKey"]:
            return fail(f"studySpots[{index}].dedupeKey must be a non-empty string")

        report_count = spot.get("reportCount")
        if not isinstance(report_count, int) or report_count < 0:
            return fail(f"studySpots[{index}].reportCount must be a non-negative integer")

    required_status_coverage = {"pending", "approved"}
    if not required_status_coverage.issubset(present_statuses):
        return fail("fixtures must include at least one pending and one approved study spot")

    for index, report in enumerate(reports, start=1):
        if not isinstance(report, dict):
            return fail(f"reports[{index}] must be an object")

        report_id = report.get("id")
        if not isinstance(report_id, str) or not report_id:
            return fail(f"reports[{index}].id must be a non-empty string")

        spot_id = report.get("spotId")
        if not isinstance(spot_id, str) or spot_id not in seen_spot_ids:
            return fail(f"reports[{index}].spotId must reference an existing study spot id")

        if report.get("reason") not in allowed_reasons:
            return fail(f"reports[{index}].reason must be one of {sorted(allowed_reasons)}")

        if "details" in report and not isinstance(report["details"], str):
            return fail(f"reports[{index}].details must be a string when provided")

        if not valid_timestamp(report.get("createdAt")):
            return fail(f"reports[{index}].createdAt must be an ISO-8601 UTC string")

    print("Seed fixture check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

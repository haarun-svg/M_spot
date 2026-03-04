#!/usr/bin/env python3
"""Validate mobile flavor and environment config strategy for MSpot."""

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
    strategy_path = root / "mobile/config/environment_strategy.json"
    firebaserc_path = root / ".firebaserc"

    try:
        strategy = load_json(strategy_path)
    except FileNotFoundError:
        return fail("mobile/config/environment_strategy.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"environment_strategy.json is not valid JSON ({exc})")

    try:
        firebaserc = load_json(firebaserc_path)
    except FileNotFoundError:
        return fail(".firebaserc is missing")
    except json.JSONDecodeError as exc:
        return fail(f".firebaserc is not valid JSON ({exc})")

    flavors = strategy.get("flavors")
    if not isinstance(flavors, list) or flavors != ["dev", "prod"]:
        return fail("Strategy flavors must equal ['dev', 'prod']")

    if strategy.get("defaultFlavor") != "dev":
        return fail("defaultFlavor must be 'dev'")

    project_aliases = strategy.get("firebaseProjectAliases")
    if not isinstance(project_aliases, dict):
        return fail("firebaseProjectAliases must be an object")

    firebaserc_projects = firebaserc.get("projects")
    if not isinstance(firebaserc_projects, dict):
        return fail(".firebaserc must include a projects object")

    dart_define_files = strategy.get("dartDefineFiles")
    if not isinstance(dart_define_files, dict):
        return fail("dartDefineFiles must be an object")

    for flavor in flavors:
        project_id = project_aliases.get(flavor)
        if not isinstance(project_id, str) or not project_id:
            return fail(f"Missing firebase project alias for flavor '{flavor}'")

        if firebaserc_projects.get(flavor) != project_id:
            return fail(
                f"Flavor '{flavor}' project '{project_id}' does not match .firebaserc"
            )

        env_file = dart_define_files.get(flavor)
        if not isinstance(env_file, str) or not env_file:
            return fail(f"Missing dartDefineFiles entry for flavor '{flavor}'")

        env_path = root / env_file
        if not env_path.exists():
            return fail(f"Env file missing for flavor '{flavor}' at {env_file}")

        try:
            env_json = load_json(env_path)
        except json.JSONDecodeError as exc:
            return fail(f"{env_file} is not valid JSON ({exc})")

        if env_json.get("APP_ENV") != flavor:
            return fail(f"{env_file} APP_ENV must be '{flavor}'")
        if env_json.get("FIREBASE_PROJECT_ID") != project_id:
            return fail(
                f"{env_file} FIREBASE_PROJECT_ID must be '{project_id}'"
            )

        if env_json.get("MAP_PROVIDER") != "google_maps_flutter":
            return fail(
                f"{env_file} MAP_PROVIDER must be 'google_maps_flutter' for MVP"
            )

        if not isinstance(env_json.get("GOOGLE_MAPS_IOS_API_KEY"), str) or not env_json[
            "GOOGLE_MAPS_IOS_API_KEY"
        ]:
            return fail(f"{env_file} GOOGLE_MAPS_IOS_API_KEY must be a non-empty string")

        if not isinstance(env_json.get("GOOGLE_MAPS_ANDROID_API_KEY"), str) or not env_json[
            "GOOGLE_MAPS_ANDROID_API_KEY"
        ]:
            return fail(
                f"{env_file} GOOGLE_MAPS_ANDROID_API_KEY must be a non-empty string"
            )

    print("Mobile environment strategy check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

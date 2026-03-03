#!/usr/bin/env python3
"""Validate Firebase service configuration files for MSpot."""

from __future__ import annotations

import json
import sys
from pathlib import Path


def fail(message: str) -> int:
    print(f"ERROR: {message}")
    return 1


def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def require_file(path: Path, label: str) -> str:
    if not path.exists():
        raise FileNotFoundError(f"{label} is missing at {path}")
    content = path.read_text(encoding="utf-8").strip()
    if not content:
        raise ValueError(f"{label} is empty at {path}")
    return content


def main() -> int:
    root = Path(__file__).resolve().parents[2]

    firebase_json_path = root / "firebase.json"
    try:
        firebase_json = load_json(firebase_json_path)
    except FileNotFoundError:
        return fail("firebase.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"firebase.json is not valid JSON ({exc})")

    firestore = firebase_json.get("firestore")
    if not isinstance(firestore, dict):
        return fail("firebase.json must include firestore configuration")

    storage = firebase_json.get("storage")
    if not isinstance(storage, dict):
        return fail("firebase.json must include storage configuration")

    functions = firebase_json.get("functions")
    if not isinstance(functions, list) or not functions:
        return fail("firebase.json must include a non-empty functions array")

    first_function = functions[0]
    if not isinstance(first_function, dict) or first_function.get("source") != "functions":
        return fail("firebase.json functions[0].source must be 'functions'")

    rules_path = root / firestore.get("rules", "")
    indexes_path = root / firestore.get("indexes", "")
    storage_rules_path = root / storage.get("rules", "")

    try:
        require_file(rules_path, "Firestore rules")
        require_file(indexes_path, "Firestore indexes")
        require_file(storage_rules_path, "Storage rules")
    except (FileNotFoundError, ValueError) as exc:
        return fail(str(exc))

    functions_package_path = root / "functions/package.json"
    functions_src_path = root / "functions/src/index.ts"
    auth_config_path = root / "infra/firebase/auth.config.json"
    admin_allowlist_path = root / "infra/firebase/admin_allowlist.txt"

    try:
        package_json = load_json(functions_package_path)
    except FileNotFoundError:
        return fail("functions/package.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"functions/package.json is not valid JSON ({exc})")

    dependencies = package_json.get("dependencies")
    if not isinstance(dependencies, dict):
        return fail("functions/package.json must include dependencies")

    required_dependencies = {"firebase-admin", "firebase-functions"}
    if not required_dependencies.issubset(dependencies.keys()):
        return fail("functions/package.json is missing firebase-admin/firebase-functions deps")

    try:
        require_file(functions_src_path, "Functions entrypoint")
    except (FileNotFoundError, ValueError) as exc:
        return fail(str(exc))

    try:
        auth_config = load_json(auth_config_path)
    except FileNotFoundError:
        return fail("infra/firebase/auth.config.json is missing")
    except json.JSONDecodeError as exc:
        return fail(f"infra/firebase/auth.config.json is not valid JSON ({exc})")

    providers = auth_config.get("providers")
    if not isinstance(providers, dict) or providers.get("anonymous") is not True:
        return fail("Auth config must enable providers.anonymous for no-login MVP")

    try:
        require_file(admin_allowlist_path, "Admin allowlist")
    except (FileNotFoundError, ValueError) as exc:
        return fail(str(exc))

    print("Firebase service configuration check passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())

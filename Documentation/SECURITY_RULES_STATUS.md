# Security Rules Status

## Current status

- Firestore and Storage rules contract tests are passing via `infra/tests/test_rules_allowed_denied.py`.
- Baseline rule structure checks are passing via `infra/scripts/verify_firestore_rules_baseline.py`.

## Command evidence

- `python3 -m pytest infra/tests -q`
- `python3 infra/scripts/verify_firestore_rules_baseline.py`

## Scope

- Public read access limited to approved spots.
- Public writes constrained to pending spot creates and report creates.
- Moderation updates restricted to admin-authenticated paths in rules contract.

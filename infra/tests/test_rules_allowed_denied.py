#!/usr/bin/env python3
"""Contract tests for Firebase rules allowed/denied access paths."""

from __future__ import annotations

import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
FIRESTORE_RULES = (ROOT / "infra/firebase/firestore.rules").read_text(encoding="utf-8")
STORAGE_RULES = (ROOT / "infra/firebase/storage.rules").read_text(encoding="utf-8")


class FirestoreRulesContractTests(unittest.TestCase):
    def test_allows_public_read_for_approved_spots(self) -> None:
        self.assertIn("allow read: if resource.data.status == 'approved';", FIRESTORE_RULES)

    def test_allows_public_pending_spot_create(self) -> None:
        self.assertIn("allow create: if isPendingStudySpotCreate();", FIRESTORE_RULES)

    def test_allows_public_report_create(self) -> None:
        self.assertIn("allow create: if isReportCreate();", FIRESTORE_RULES)

    def test_allows_admin_moderation_updates_only(self) -> None:
        self.assertIn("allow update: if isAdminModerationUpdate();", FIRESTORE_RULES)
        self.assertIn("request.auth != null && request.auth.token.admin == true", FIRESTORE_RULES)

    def test_denies_study_spot_deletes(self) -> None:
        self.assertIn("allow delete: if false;", FIRESTORE_RULES)

    def test_denies_report_reads_updates_and_deletes(self) -> None:
        self.assertIn("allow read, update, delete: if false;", FIRESTORE_RULES)

    def test_denies_all_other_firestore_paths(self) -> None:
        self.assertIn("allow read, write: if false;", FIRESTORE_RULES)


class StorageRulesContractTests(unittest.TestCase):
    def test_allows_public_reads_for_spot_photos(self) -> None:
        self.assertIn("allow read: if true;", STORAGE_RULES)

    def test_allows_valid_photo_upload_create_only(self) -> None:
        self.assertIn("allow create: if isSpotPhotoUpload()", STORAGE_RULES)
        self.assertIn("photoFilename.matches('^[A-Za-z0-9_-]{8,120}", STORAGE_RULES)
        self.assertIn(".jpg$');", STORAGE_RULES)

    def test_denies_photo_update_and_delete(self) -> None:
        self.assertIn("allow update, delete: if false;", STORAGE_RULES)

    def test_denies_all_other_storage_paths(self) -> None:
        self.assertIn("allow read, write: if false;", STORAGE_RULES)


if __name__ == "__main__":
    unittest.main()

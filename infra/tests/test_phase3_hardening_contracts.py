from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
TASKS_MD = REPO_ROOT / "Documentation" / "TASKS.md"
FUNCTIONS_INDEX_TS = REPO_ROOT / "functions" / "src" / "index.ts"
ADMIN_INDEX_HTML = REPO_ROOT / "admin" / "index.html"
ADMIN_APP_JS = REPO_ROOT / "admin" / "app.js"
MAP_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "map_tab.dart"


class PhaseThreeHardeningContractTests(unittest.TestCase):
    def test_functions_apply_profanity_duplicate_and_bounds_flags(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("sanitizeProfanity", content)
        self.assertIn("detectPotentialDuplicate", content)
        self.assertIn("DUPLICATE_DISTANCE_THRESHOLD_METERS = 25", content)
        self.assertIn("isOutOfCampusBounds", content)
        self.assertIn("moderationFlags", content)
        self.assertIn("profanityFlagged", content)
        self.assertIn("potentialDuplicate", content)
        self.assertIn("outOfBounds", content)
        self.assertIn("imageFlagged", content)

    def test_functions_enforce_app_check_rate_limits_and_idempotency(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("getAppCheck", content)
        self.assertIn("verifyAppCheckTokenIfRequired", content)
        self.assertIn("enforceRateLimit", content)
        self.assertIn("RATE_LIMIT_COLLECTION", content)
        self.assertIn("claimIdempotency", content)
        self.assertIn("IDEMPOTENCY_COLLECTION", content)
        self.assertIn("idempotencyReplay", content)

    def test_functions_include_quota_and_cleanup_workflow(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("PHOTO_UPLOAD_DAILY_LIMIT", content)
        self.assertIn('action: "photo-upload"', content)
        self.assertIn("cleanupOrphanedPhotos = onSchedule", content)
        self.assertIn("cleanupOrphanedPhotoFiles", content)
        self.assertIn("runPhotoCleanup = onRequest", content)

    def test_functions_include_moderation_audit_endpoint(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("MODERATION_AUDIT_COLLECTION", content)
        self.assertIn("writeModerationAudit", content)
        self.assertIn("export const moderationAudit = onRequest", content)
        self.assertIn("previousStatus", content)
        self.assertIn("nextStatus", content)

    def test_admin_ui_contains_flags_remove_and_audit_panels(self) -> None:
        content = ADMIN_INDEX_HTML.read_text(encoding="utf-8")

        self.assertIn("id=\"detail-flags\"", content)
        self.assertIn("id=\"remove-button\"", content)
        self.assertIn("id=\"audit-list\"", content)
        self.assertIn("Moderation audit", content)

    def test_admin_app_renders_flags_and_audit_data(self) -> None:
        content = ADMIN_APP_JS.read_text(encoding="utf-8")

        self.assertIn("extractFlagLabels", content)
        self.assertIn("renderFlagPills", content)
        self.assertIn("loadModerationAudit", content)
        self.assertIn("moderationAudit?adminEmail", content)
        self.assertIn("Spot removed.", content)

    def test_mobile_requests_include_app_check_and_idempotency_keys(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("FIREBASE_APP_CHECK_TOKEN", content)
        self.assertIn("X-Firebase-AppCheck", content)
        self.assertIn("idempotencyKey", content)
        self.assertIn("submit-", content)
        self.assertIn("report-", content)

    def test_phase3_has_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        phase3_start = content.index("## Phase 3 - Moderation, Safety, and Abuse Hardening")
        phase4_start = content.index("## Phase 4 - Release Readiness & Operations")
        phase3_block = content[phase3_start:phase4_start]

        self.assertNotIn("- [ ]", phase3_block)


if __name__ == "__main__":
    unittest.main()

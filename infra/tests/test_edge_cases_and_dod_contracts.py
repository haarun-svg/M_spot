from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]

TASKS_MD = REPO_ROOT / "Documentation" / "TASKS.md"
FUNCTIONS_INDEX_TS = REPO_ROOT / "functions" / "src" / "index.ts"
ADMIN_APP_JS = REPO_ROOT / "admin" / "app.js"
MAP_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "map_tab.dart"
MORE_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "more_tab.dart"
FAVORITES_STORE_DART = (
    REPO_ROOT / "mobile" / "app" / "lib" / "services" / "favorites_local_store.dart"
)

EDGE_CASES_E2E = REPO_ROOT / "functions" / "verify_edge_cases_e2e.js"

RETENTION_POLICY_DOC = REPO_ROOT / "Documentation" / "DATA_RETENTION_POLICY.md"
EDGE_CASE_REPORT_DOC = REPO_ROOT / "Documentation" / "EDGE_CASES_VALIDATION_REPORT.md"
SECURITY_RULES_STATUS_DOC = REPO_ROOT / "Documentation" / "SECURITY_RULES_STATUS.md"
BETA_BUILD_STATUS_DOC = REPO_ROOT / "Documentation" / "BETA_BUILD_STATUS.md"
MODERATION_SIGNOFF_DOC = REPO_ROOT / "Documentation" / "MODERATION_WORKFLOW_SIGNOFF.md"


class EdgeCasesAndDoDContractTests(unittest.TestCase):
    def test_edge_case_e2e_script_exists(self) -> None:
        self.assertTrue(EDGE_CASES_E2E.is_file(), "Expected edge-case e2e script")
        content = EDGE_CASES_E2E.read_text(encoding="utf-8")

        self.assertIn("listPendingSpots", content)
        self.assertIn("moderationAudit", content)
        self.assertIn("runPhotoCleanup", content)
        self.assertIn("reportCount", content)
        self.assertIn("idempotencyReplay", content)

    def test_admin_session_expiry_and_unauthorized_paths_are_handled(self) -> None:
        content = ADMIN_APP_JS.read_text(encoding="utf-8")

        self.assertIn("Session expired. Please sign in again.", content)
        self.assertIn("Access denied: this account is not on the admin allowlist.", content)

    def test_submit_flow_contains_timeout_and_intermittent_connection_messaging(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("Upload timeout. Please retry.", content)
        self.assertIn("Function timeout. Please retry.", content)
        self.assertIn("Intermittent connection drop detected. Check network and retry.", content)

    def test_privacy_paths_include_exif_strip_and_disclaimer(self) -> None:
        functions_content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")
        more_tab_content = MORE_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("stripJpegExif", functions_content)
        self.assertIn("Submitted content and reports may be", more_tab_content)
        self.assertIn("retained for moderation and safety review.", more_tab_content)

    def test_favorites_persistence_contract_exists(self) -> None:
        content = FAVORITES_STORE_DART.read_text(encoding="utf-8")

        self.assertIn("mspot_favorites.json", content)
        self.assertIn("readAsString", content)
        self.assertIn("writeAsString", content)

    def test_required_edge_case_and_dod_docs_exist(self) -> None:
        for doc in [
            RETENTION_POLICY_DOC,
            EDGE_CASE_REPORT_DOC,
            SECURITY_RULES_STATUS_DOC,
            BETA_BUILD_STATUS_DOC,
            MODERATION_SIGNOFF_DOC,
        ]:
            self.assertTrue(doc.is_file(), f"Expected doc to exist: {doc}")

    def test_edge_case_block_has_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        start = content.index("## Explicit Edge Cases to Validate (Do Not Skip)")
        end = content.index("## Definition of Done (MVP)")
        block = content[start:end]

        self.assertNotIn("- [ ]", block)

    def test_definition_of_done_block_has_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        start = content.index("## Definition of Done (MVP)")
        block = content[start:]

        self.assertNotIn("- [ ]", block)


if __name__ == "__main__":
    unittest.main()

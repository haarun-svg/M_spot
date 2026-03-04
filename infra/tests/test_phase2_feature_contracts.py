from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
TASKS_MD = REPO_ROOT / "Documentation" / "TASKS.md"
ACCEPTANCE_DOC = REPO_ROOT / "Documentation" / "PHASE2_ACCEPTANCE_PASS.md"

FAVORITES_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "favorites_tab.dart"
MORE_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "more_tab.dart"
FAVORITES_STORE_DART = (
    REPO_ROOT / "mobile" / "app" / "lib" / "services" / "favorites_local_store.dart"
)
FUNCTIONS_INDEX_TS = REPO_ROOT / "functions" / "src" / "index.ts"
VERTICAL_SLICE_E2E = REPO_ROOT / "functions" / "verify_vertical_slice_e2e.js"


class PhaseTwoFeatureContractTests(unittest.TestCase):
    def test_favorites_tab_uses_local_ids_and_unavailable_state(self) -> None:
        content = FAVORITES_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("favoriteSpotIds", content)
        self.assertIn("fetchSpotsByIds", content)
        self.assertIn("Unavailable", content)
        self.assertIn("Unfavorite", content)

    def test_local_favorites_storage_is_persisted_on_device(self) -> None:
        content = FAVORITES_STORE_DART.read_text(encoding="utf-8")

        self.assertIn("mspot_favorites.json", content)
        self.assertIn("Directory.systemTemp.path", content)
        self.assertIn("jsonEncode", content)
        self.assertIn("writeAsString", content)

    def test_more_tab_includes_required_mvp_screens(self) -> None:
        content = MORE_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("Dark mode toggle", content)
        self.assertIn("About", content)
        self.assertIn("Data disclaimer", content)
        self.assertIn("Contact / report issue link", content)

    def test_functions_support_phase1_and_phase2_endpoints(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("export const approvedSpots = onRequest", content)
        self.assertIn("export const lookupSpots = onRequest", content)
        self.assertIn("export const reportSpot = onRequest", content)
        self.assertIn("export const listPendingSpots = onRequest", content)
        self.assertIn("export const moderateSpot = onRequest", content)
        self.assertIn("reportCount: FieldValue.increment(1)", content)
        self.assertIn("reviewedAt: FieldValue.serverTimestamp()", content)
        self.assertIn("reviewedBy: payload.adminEmail", content)
        self.assertIn("decisionReason", content)
        self.assertIn("photoBase64", content)
        self.assertIn("uploadSpotPhoto", content)

    def test_vertical_slice_e2e_script_exists(self) -> None:
        self.assertTrue(VERTICAL_SLICE_E2E.is_file(), "Expected vertical slice script")
        content = VERTICAL_SLICE_E2E.read_text(encoding="utf-8")

        self.assertIn("submitSpot", content)
        self.assertIn("listPendingSpots", content)
        self.assertIn("moderateSpot", content)
        self.assertIn("approvedSpots", content)

    def test_phase2_acceptance_document_records_checklist_and_gap_log(self) -> None:
        self.assertTrue(ACCEPTANCE_DOC.is_file(), "Expected phase2 acceptance doc")
        content = ACCEPTANCE_DOC.read_text(encoding="utf-8")

        self.assertIn("Section 13 checklist", content)
        self.assertIn("User can browse approved spots on map with clusters", content)
        self.assertIn("User can filter by Central/North/Downtown", content)
        self.assertIn("Admin can approve/reject; approved spot appears for all users", content)
        self.assertIn("Gaps and blockers log", content)

    def test_phase1_and_phase2_have_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        phase1_start = content.index("## Phase 1 - Vertical Slice MVP")
        phase3_start = content.index("## Phase 3 - Moderation, Safety, and Abuse Hardening")
        phase1_phase2_block = content[phase1_start:phase3_start]

        self.assertNotIn("- [ ]", phase1_phase2_block)


if __name__ == "__main__":
    unittest.main()

from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
TASKS_MD = REPO_ROOT / "Documentation" / "TASKS.md"

MAP_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "map_tab.dart"
ADMIN_APP_JS = REPO_ROOT / "admin" / "app.js"

SMOKE_E2E = REPO_ROOT / "functions" / "verify_phase4_smoke_e2e.js"
PERF_E2E = REPO_ROOT / "functions" / "verify_map_performance_e2e.js"
MALFORMED_E2E = REPO_ROOT / "functions" / "verify_malformed_inputs_e2e.js"

QUALITY_REPORT = REPO_ROOT / "Documentation" / "PHASE4_QUALITY_REPORT.md"
DASHBOARDS_DOC = REPO_ROOT / "infra" / "observability" / "crash_error_dashboards.md"
ALERTS_DOC = REPO_ROOT / "infra" / "observability" / "alerts.md"
ALERT_POLICY = REPO_ROOT / "infra" / "observability" / "alerts.policy.json"

LAUNCH_PREP_DOC = REPO_ROOT / "Documentation" / "LAUNCH_PREP.md"
MODERATION_SOP_DOC = REPO_ROOT / "Documentation" / "MODERATION_SOP.md"
ROLLBACK_DOC = REPO_ROOT / "Documentation" / "ROLLBACK_AND_INCIDENT_RESPONSE.md"
RC_DOC = REPO_ROOT / "Documentation" / "RELEASE_CANDIDATE.md"


class PhaseFourReadinessContractTests(unittest.TestCase):
    def test_quality_scripts_exist(self) -> None:
        self.assertTrue(SMOKE_E2E.is_file(), "Expected phase4 smoke script")
        self.assertTrue(PERF_E2E.is_file(), "Expected map performance script")
        self.assertTrue(MALFORMED_E2E.is_file(), "Expected malformed-input script")

    def test_quality_scripts_cover_required_journeys(self) -> None:
        smoke_content = SMOKE_E2E.read_text(encoding="utf-8")

        self.assertIn("approvedSpots", smoke_content)
        self.assertIn("submitSpot", smoke_content)
        self.assertIn("moderateSpot", smoke_content)
        self.assertIn("lookupSpots", smoke_content)
        self.assertIn("reportSpot", smoke_content)

    def test_map_tab_handles_denied_location_offline_and_no_photo_states(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("Location permission denied. Enable location services to recenter.", content)
        self.assertIn("Offline or poor network detected. Retry when connection improves.", content)
        self.assertIn("No photo attached.", content)
        self.assertIn("child: const Text('Retry')", content)

    def test_analytics_events_are_instrumented(self) -> None:
        mobile_content = MAP_TAB_DART.read_text(encoding="utf-8")
        admin_content = ADMIN_APP_JS.read_text(encoding="utf-8")

        for event_name in [
            "map_opened",
            "marker_tapped",
            "add_spot_started",
            "pin_placed",
            "submit_success",
            "submit_failed",
            "favorite_toggled",
            "report_submitted",
        ]:
            self.assertIn(event_name, mobile_content)

        self.assertIn("admin_approved", admin_content)
        self.assertIn("admin_rejected", admin_content)

    def test_observability_assets_exist(self) -> None:
        self.assertTrue(QUALITY_REPORT.is_file(), "Expected phase4 quality report")
        self.assertTrue(DASHBOARDS_DOC.is_file(), "Expected crash dashboard doc")
        self.assertTrue(ALERTS_DOC.is_file(), "Expected alerts doc")
        self.assertTrue(ALERT_POLICY.is_file(), "Expected alerts policy json")

    def test_launch_prep_assets_exist(self) -> None:
        self.assertTrue(LAUNCH_PREP_DOC.is_file(), "Expected launch prep doc")
        self.assertTrue(MODERATION_SOP_DOC.is_file(), "Expected moderation SOP doc")
        self.assertTrue(ROLLBACK_DOC.is_file(), "Expected rollback doc")
        self.assertTrue(RC_DOC.is_file(), "Expected release candidate doc")

    def test_phase4_has_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        phase4_start = content.index("## Phase 4 - Release Readiness & Operations")
        map_provider_start = content.index("## Map Provider Decision (Locked for MVP)")
        phase4_block = content[phase4_start:map_provider_start]

        self.assertNotIn("- [ ]", phase4_block)


if __name__ == "__main__":
    unittest.main()

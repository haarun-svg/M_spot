from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
MAIN_DART = REPO_ROOT / "mobile" / "app" / "lib" / "main.dart"
MAP_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "map_tab.dart"
GOOGLE_MAPS_SERVICE_DART = (
    REPO_ROOT / "mobile" / "app" / "lib" / "map" / "google_maps_service.dart"
)
FUNCTIONS_INDEX_TS = REPO_ROOT / "functions" / "src" / "index.ts"


class MobileBottomTabShellTests(unittest.TestCase):
    def test_main_shell_file_exists(self) -> None:
        self.assertTrue(MAIN_DART.is_file(), "Expected mobile/app/lib/main.dart to exist")

    def test_main_shell_defines_required_tabs(self) -> None:
        content = MAIN_DART.read_text(encoding="utf-8")

        required_labels = ["label: 'Map'", "label: 'Favorites'", "label: 'More'"]
        for label in required_labels:
            self.assertIn(label, content)

        required_tabs = ["MapTab()", "FavoritesTab()", "MoreTab()"]
        for tab in required_tabs:
            self.assertIn(tab, content)

    def test_main_shell_supports_dark_mode_theme_switching(self) -> None:
        content = MAIN_DART.read_text(encoding="utf-8")

        self.assertIn("ValueListenableBuilder<ThemeMode>", content)
        self.assertIn("AppThemeController.instance.themeMode", content)
        self.assertIn("darkTheme: ThemeData", content)
        self.assertIn("themeMode: mode", content)

    def test_map_tab_has_umich_default_viewport(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("const MapViewport kUmichDefaultViewport", content)
        self.assertIn("latitude: 42.2780", content)
        self.assertIn("longitude: -83.7382", content)
        self.assertIn("zoom: 14.0", content)

    def test_map_tab_queries_and_renders_approved_spots(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("fetchApprovedSpots", content)
        self.assertIn("spot.status == SpotStatus.approved", content)
        self.assertIn("FutureBuilder<List<StudySpot>>", content)
        self.assertIn("Approved spots:", content)

    def test_map_tab_includes_spot_detail_bottom_sheet(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("showModalBottomSheet<void>", content)
        self.assertIn("SpotDetailSheet", content)
        self.assertIn("Text('Tags:", content)
        self.assertIn("Text('Vibe:", content)
        self.assertIn("No notes added for this spot.", content)
        self.assertIn("No photo attached.", content)

    def test_map_tab_add_spot_fab_enters_pin_mode(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("FloatingActionButton.extended", content)
        self.assertIn("'Add Spot'", content)
        self.assertIn("void _enterPinMode()", content)
        self.assertIn("_isPinMode = true", content)
        self.assertIn("Pin Mode active", content)

    def test_map_tab_supports_tap_place_and_drag_adjust_pin(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")
        map_service_content = GOOGLE_MAPS_SERVICE_DART.read_text(encoding="utf-8")

        self.assertIn("void _placePin", content)
        self.assertIn("void _dragPin", content)
        self.assertIn("onTapDown: (TapDownDetails details)", map_service_content)
        self.assertIn("onPanUpdate: (DragUpdateDetails details)", map_service_content)
        self.assertIn("Tap to place pin, drag to adjust", map_service_content)

    def test_map_tab_add_spot_form_title_is_required(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("void _openAddSpotFormSheet", content)
        self.assertIn("TextFormField", content)
        self.assertIn("labelText: 'Title'", content)
        self.assertIn("Title is required.", content)
        self.assertIn("Title must be 2-60 characters.", content)

    def test_map_tab_add_spot_form_vibe_is_required(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("DropdownButtonFormField<String>", content)
        self.assertIn("labelText: 'Vibe'", content)
        self.assertIn("value: 'low_key'", content)
        self.assertIn("value: 'moderate'", content)
        self.assertIn("value: 'crowded'", content)
        self.assertIn("Vibe is required.", content)

    def test_map_tab_add_spot_form_tags_are_optional_max_eight(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("_parseTagsInput", content)
        self.assertIn("labelText: 'Tags (optional)'", content)
        self.assertIn("You can add up to 8 tags.", content)
        self.assertIn("parsedTags.length > 8", content)

    def test_map_tab_add_spot_form_notes_are_optional_max_240(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("labelText: 'Notes (optional)'", content)
        self.assertIn("maxLength: 240", content)
        self.assertIn("Notes must be 240 characters or fewer.", content)
        self.assertIn("notes.length > 240", content)

    def test_map_tab_supports_optional_single_photo_upload(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("Upload sample photo (optional)", content)
        self.assertIn("Maximum 1 image upload per spot.", content)
        self.assertIn("kSamplePhotoBase64", content)
        self.assertIn("photoBase64", content)

    def test_map_tab_submits_pending_spot_to_backend(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("class PendingStudySpotSubmission", content)
        self.assertIn("Future<String> submitPendingSpot", content)
        self.assertIn("widget.repository.submitPendingSpot(submission)", content)
        self.assertIn("Uri.parse('${_functionsBaseUrl()}/submitSpot')", content)

    def test_map_tab_shows_submission_success_state(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("Submitted for review.", content)
        self.assertIn("ScaffoldMessenger.of(context).showSnackBar", content)

    def test_map_tab_supports_filter_chips_clustering_and_recenter(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")
        map_service_content = GOOGLE_MAPS_SERVICE_DART.read_text(encoding="utf-8")

        self.assertIn("ChoiceChip", content)
        self.assertIn("MapEntry<String, String>('all', 'All')", content)
        self.assertIn("MapEntry<String, String>('central', 'Central')", content)
        self.assertIn("MapEntry<String, String>('north', 'North')", content)
        self.assertIn("MapEntry<String, String>('downtown', 'Downtown')", content)
        self.assertIn("_clusterSpotsForZoom", content)
        self.assertIn("Clustered markers active", map_service_content)
        self.assertIn("void _recenterMap()", content)

    def test_map_tab_has_retry_and_duplicate_submit_guard(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("OutlinedButton(", content)
        self.assertIn("child: const Text('Retry')", content)
        self.assertIn("onPressed: isSubmitting", content)
        self.assertIn("isSubmitting ? 'Submitting...' : 'Save details'", content)

    def test_map_tab_includes_report_flow_from_spot_detail(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("OutlinedButton.icon", content)
        self.assertIn("label: const Text('Report')", content)
        self.assertIn("class ReportSpotSubmission", content)
        self.assertIn("value: 'spam'", content)
        self.assertIn("value: 'duplicate'", content)
        self.assertIn("value: 'inappropriate'", content)
        self.assertIn("value: 'wrong_location'", content)
        self.assertIn("value: 'other'", content)
        self.assertIn("Report submitted.", content)

    def test_functions_submit_spot_sets_pending_server_timestamp(self) -> None:
        content = FUNCTIONS_INDEX_TS.read_text(encoding="utf-8")

        self.assertIn("export const submitSpot = onRequest", content)
        self.assertIn("status: \"pending\"", content)
        self.assertIn("createdAt: FieldValue.serverTimestamp()", content)


if __name__ == "__main__":
    unittest.main()

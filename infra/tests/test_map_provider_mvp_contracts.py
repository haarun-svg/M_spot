from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]

TASKS_MD = REPO_ROOT / "Documentation" / "TASKS.md"
MAP_PROVIDER_SETUP_DOC = REPO_ROOT / "Documentation" / "MAP_PROVIDER_MVP_SETUP.md"

MAP_SERVICE_DART = REPO_ROOT / "mobile" / "app" / "lib" / "map" / "map_service.dart"
MAP_REGISTRY_DART = REPO_ROOT / "mobile" / "app" / "lib" / "map" / "map_service_registry.dart"
GOOGLE_MAPS_SERVICE_DART = (
    REPO_ROOT / "mobile" / "app" / "lib" / "map" / "google_maps_service.dart"
)
MAPBOX_STUB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "map" / "mapbox_stub_service.dart"
MAP_TAB_DART = REPO_ROOT / "mobile" / "app" / "lib" / "screens" / "map_tab.dart"

DEV_ENV_JSON = REPO_ROOT / "mobile" / "config" / "env" / "dev.json"
PROD_ENV_JSON = REPO_ROOT / "mobile" / "config" / "env" / "prod.json"

GOOGLE_MAPS_SECURITY_JSON = REPO_ROOT / "infra" / "maps" / "google_maps_security.json"
VERIFY_GOOGLE_MAPS_SETUP_SCRIPT = REPO_ROOT / "infra" / "scripts" / "verify_google_maps_setup.py"
VERIFY_MOBILE_ENV_SCRIPT = REPO_ROOT / "infra" / "scripts" / "verify_mobile_env_config.py"


class MapProviderMvpContractTests(unittest.TestCase):
    def test_map_service_abstraction_exists(self) -> None:
        self.assertTrue(MAP_SERVICE_DART.is_file(), "Expected map service abstraction file")
        content = MAP_SERVICE_DART.read_text(encoding="utf-8")

        self.assertIn("abstract class MapService", content)
        self.assertIn("class MapSurfaceRequest", content)
        self.assertIn("providerPackage", content)

    def test_google_maps_is_selected_for_mvp(self) -> None:
        registry_content = MAP_REGISTRY_DART.read_text(encoding="utf-8")
        google_content = GOOGLE_MAPS_SERVICE_DART.read_text(encoding="utf-8")

        self.assertIn("defaultValue: 'google_maps_flutter'", registry_content)
        self.assertIn("return GoogleMapsService()", registry_content)
        self.assertIn("providerPackage => 'google_maps_flutter'", google_content)

    def test_map_adapter_is_swappable_and_has_fallback_logging(self) -> None:
        registry_content = MAP_REGISTRY_DART.read_text(encoding="utf-8")
        google_content = GOOGLE_MAPS_SERVICE_DART.read_text(encoding="utf-8")
        mapbox_content = MAPBOX_STUB_DART.read_text(encoding="utf-8")

        self.assertIn("mapbox_stub", registry_content)
        self.assertIn("MapboxStubService", registry_content)
        self.assertIn("SIMULATE_MAP_LOAD_FAILURE", google_content)
        self.assertIn("Map load failed. Retry.", google_content)
        self.assertIn("google_maps_flutter failed to render map tiles", google_content)
        self.assertIn("Mapbox adapter stub", mapbox_content)

    def test_map_tab_consumes_map_service_registry(self) -> None:
        content = MAP_TAB_DART.read_text(encoding="utf-8")

        self.assertIn("MapServiceRegistry.resolve()", content)
        self.assertIn("_mapService.buildSurface", content)
        self.assertIn("Provider: google_maps_flutter", GOOGLE_MAPS_SERVICE_DART.read_text(encoding="utf-8"))

    def test_env_files_define_google_maps_provider_and_keys(self) -> None:
        dev_content = DEV_ENV_JSON.read_text(encoding="utf-8")
        prod_content = PROD_ENV_JSON.read_text(encoding="utf-8")

        for content in (dev_content, prod_content):
            self.assertIn('"MAP_PROVIDER": "google_maps_flutter"', content)
            self.assertIn('"GOOGLE_MAPS_IOS_API_KEY"', content)
            self.assertIn('"GOOGLE_MAPS_ANDROID_API_KEY"', content)

    def test_google_maps_setup_artifacts_exist(self) -> None:
        self.assertTrue(MAP_PROVIDER_SETUP_DOC.is_file(), "Expected map provider setup documentation")
        self.assertTrue(GOOGLE_MAPS_SECURITY_JSON.is_file(), "Expected google maps security config")
        self.assertTrue(
            VERIFY_GOOGLE_MAPS_SETUP_SCRIPT.is_file(),
            "Expected google maps setup verification script",
        )

    def test_mobile_env_verifier_and_google_maps_verifier_include_mvp_checks(self) -> None:
        env_script_content = VERIFY_MOBILE_ENV_SCRIPT.read_text(encoding="utf-8")
        map_setup_script_content = VERIFY_GOOGLE_MAPS_SETUP_SCRIPT.read_text(encoding="utf-8")

        self.assertIn("MAP_PROVIDER must be 'google_maps_flutter' for MVP", env_script_content)
        self.assertIn("GOOGLE_MAPS_IOS_API_KEY", env_script_content)
        self.assertIn("GOOGLE_MAPS_ANDROID_API_KEY", env_script_content)

        self.assertIn("provider must be 'google_maps_flutter'", map_setup_script_content)
        self.assertIn("thresholdsPercent must equal [50, 80, 100]", map_setup_script_content)
        self.assertIn("physicalDeviceVerification", map_setup_script_content)

    def test_map_provider_block_has_no_remaining_unchecked_tasks(self) -> None:
        content = TASKS_MD.read_text(encoding="utf-8")
        start = content.index("## Map Provider Decision (Locked for MVP)")
        end = content.index("## Explicit Edge Cases to Validate (Do Not Skip)")
        block = content[start:end]

        self.assertNotIn("- [ ]", block)


if __name__ == "__main__":
    unittest.main()

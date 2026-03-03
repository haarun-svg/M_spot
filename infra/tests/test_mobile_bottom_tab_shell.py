from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
MAIN_DART = REPO_ROOT / "mobile" / "app" / "lib" / "main.dart"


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


if __name__ == "__main__":
    unittest.main()

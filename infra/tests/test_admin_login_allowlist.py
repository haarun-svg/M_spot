from pathlib import Path
import unittest


REPO_ROOT = Path(__file__).resolve().parents[2]
ADMIN_INDEX_HTML = REPO_ROOT / "admin" / "index.html"
ADMIN_APP_JS = REPO_ROOT / "admin" / "app.js"
ADMIN_STYLES_CSS = REPO_ROOT / "admin" / "styles.css"


class AdminLoginAllowlistTests(unittest.TestCase):
    def test_admin_login_files_exist(self) -> None:
        self.assertTrue(ADMIN_INDEX_HTML.is_file(), "Expected admin/index.html to exist")
        self.assertTrue(ADMIN_APP_JS.is_file(), "Expected admin/app.js to exist")
        self.assertTrue(ADMIN_STYLES_CSS.is_file(), "Expected admin/styles.css to exist")

    def test_admin_index_contains_login_form_elements(self) -> None:
        content = ADMIN_INDEX_HTML.read_text(encoding="utf-8")

        self.assertIn("id=\"admin-login-form\"", content)
        self.assertIn("id=\"admin-email\"", content)
        self.assertIn("id=\"admin-password\"", content)
        self.assertIn("id=\"admin-login-button\"", content)
        self.assertIn("id=\"admin-signout-button\"", content)

    def test_admin_app_uses_firebase_auth_sign_in(self) -> None:
        content = ADMIN_APP_JS.read_text(encoding="utf-8")

        self.assertIn("signInWithEmailAndPassword", content)
        self.assertIn("onAuthStateChanged", content)
        self.assertIn("signOut", content)
        self.assertIn("initializeApp", content)

    def test_admin_app_enforces_allowlist_email_gate(self) -> None:
        content = ADMIN_APP_JS.read_text(encoding="utf-8")

        self.assertIn("../infra/firebase/admin_allowlist.txt", content)
        self.assertIn("Access denied: this account is not on the admin allowlist.", content)
        self.assertIn("allowlistedEmails.has(email)", content)

    def test_admin_panel_contains_pending_queue_and_detail_preview(self) -> None:
        index_content = ADMIN_INDEX_HTML.read_text(encoding="utf-8")

        self.assertIn("id=\"pending-queue\"", index_content)
        self.assertIn("id=\"queue-refresh-button\"", index_content)
        self.assertIn("id=\"pending-detail\"", index_content)
        self.assertIn("id=\"detail-map-preview\"", index_content)
        self.assertIn("id=\"detail-flags\"", index_content)
        self.assertIn("id=\"audit-list\"", index_content)

    def test_admin_app_supports_moderation_actions(self) -> None:
        content = ADMIN_APP_JS.read_text(encoding="utf-8")

        self.assertIn("moderateSelectedSpot", content)
        self.assertIn('moderateSelectedSpot("approve")', content)
        self.assertIn('moderateSelectedSpot("reject")', content)
        self.assertIn('moderateSelectedSpot("remove")', content)
        self.assertIn("decisionReason", content)
        self.assertIn("listPendingSpots", content)
        self.assertIn("moderateSpot", content)
        self.assertIn("moderationAudit", content)
        self.assertIn("Reason is required for reject/remove actions.", content)


if __name__ == "__main__":
    unittest.main()

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).parent


class InstallScriptTests(unittest.TestCase):
    def test_powershell_identity_substitution_is_literal(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        self.assertIn(".Replace('{{GIT_NAME}}', $shellName)", script)
        self.assertIn(".Replace('{{GIT_EMAIL}}', $shellEmail)", script)
        self.assertNotIn("-replace '\\{\\{GIT_NAME\\}\\}'", script)
        self.assertNotIn("-replace '\\{\\{GIT_EMAIL\\}\\}'", script)

    def test_powershell_product_substitution_is_literal(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        self.assertIn(".Replace('{{PRODUCT}}', $name)", script)
        self.assertNotIn("-replace '\\{\\{PRODUCT\\}\\}'", script)

    def test_bash_installer_ignores_cdpath_for_relative_targets(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            target = root / "app"
            target.mkdir()
            env = os.environ.copy()
            env["CDPATH"] = "."

            result = subprocess.run(
                ["bash", str(ROOT / "install.sh"), "--target-repo", "app"],
                cwd=root,
                env=env,
                text=True,
                capture_output=True,
            )

            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            self.assertTrue((target / ".devin" / "blueprint.yaml").is_file())
            self.assertTrue((target / "BUGBOT.md").is_file())


if __name__ == "__main__":
    unittest.main()

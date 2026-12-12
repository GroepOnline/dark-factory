import os
import shutil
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

    def test_bash_installer_refuses_the_containing_kitchen_repo(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp) / "kitchen"
            pack = root / "templates" / "product-bootstrap"
            shutil.copytree(ROOT, pack)
            sentinel = root / "BUGBOT.md"
            sentinel.write_text("kitchen canonical file\n", encoding="utf-8")

            result = subprocess.run(
                ["bash", str(pack / "install.sh"), "--target-repo", "."],
                cwd=root,
                text=True,
                capture_output=True,
            )

            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn("inside the repository that contains the installer", result.stderr)
            self.assertEqual(sentinel.read_text(encoding="utf-8"), "kitchen canonical file\n")

            alias = Path(tmp) / "kitchen-alias"
            alias.symlink_to(root, target_is_directory=True)
            aliased = subprocess.run(
                ["bash", str(pack / "install.sh"), "--target-repo", str(alias)],
                cwd=root,
                text=True,
                capture_output=True,
            )
            self.assertNotEqual(aliased.returncode, 0, aliased.stdout)
            self.assertEqual(sentinel.read_text(encoding="utf-8"), "kitchen canonical file\n")

    def test_powershell_installer_has_the_same_self_install_guard(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        self.assertIn("inside the repository that contains the installer", script)
        self.assertIn("Resolve-FinalPath", script)
        self.assertIn("LinkTarget", script)

    def test_powershell_installer_canonicalizes_parent_links_before_relative_targets(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        self.assertIn("$parent = [IO.Path]::GetDirectoryName($full)", script)
        self.assertIn("$canonicalParent = Resolve-FinalPath -Path $parent -Depth ($Depth + 1)", script)
        self.assertIn("$full = Join-Path $canonicalParent $leaf", script)

    def test_powershell_installer_normalizes_folder_mounted_volume_targets(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        self.assertIn("$linkTarget -match '^Volume\\{[0-9a-fA-F-]+\\}\\\\?$'", script)
        self.assertIn("$linkTarget = '\\\\?\\' + $linkTarget", script)


    def test_powershell_installer_uses_literal_paths_after_link_resolution(self):
        script = (ROOT / "install.ps1").read_text(encoding="utf-8")

        for wildcard_aware in (
            "Test-Path $TargetRepo",
            "(Resolve-Path $TargetRepo)",
            "Copy-Item -Force (Join-Path",
            "Get-Content (Join-Path",
            "Test-Path $gatesDir",
            "Test-Path $pkg",
            "Test-Path $wire",
            "Get-ChildItem -Path $gatesDir",
            "Copy-Item -Force $_.FullName",
            "Push-Location $TargetRepo",
        ):
            self.assertNotIn(wildcard_aware, script)
        self.assertIn("Push-Location -LiteralPath $TargetRepo", script)



if __name__ == "__main__":
    unittest.main()

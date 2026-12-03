"""The embedded list icons name exactly the icons of scripts/ui/embed_icons.py
and keep their game-icons.net CC BY 3.0 credit (UI-10)."""
import pathlib
import subprocess
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
MODULE = ROOT / "src" / "adapters" / "ui" / "lotj-icons.lua"


class EmbedIconsTest(unittest.TestCase):
    def test_module_names_every_icon(self):
        result = subprocess.run([sys.executable, str(ROOT / "scripts" / "ui" / "embed_icons.py"), "--check"],
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_credit_and_licence(self):
        text = MODULE.read_text(encoding="utf-8")
        self.assertIn("game-icons.net", text)
        self.assertIn("CC BY 3.0", text)
        self.assertIn("creativecommons.org/licenses/by/3.0", text)

    def test_readme_credits_the_icons(self):
        self.assertIn("game-icons.net", (ROOT / "README.md").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()

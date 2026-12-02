"""The feedback page builder (scripts/docs/build_feedback_pages.py) renders the docs' markdown subset."""
import importlib.util
import tempfile
import unittest
from pathlib import Path

SPEC = importlib.util.spec_from_file_location("pages", Path(__file__).resolve().parents[1] / "scripts/docs/build_feedback_pages.py")
pages = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(pages)


class RenderTests(unittest.TestCase):
    def links(self):
        return {"docs": {"other.md": "questions"}, "images": set()}

    def test_markdown_subset(self):
        links = self.links()
        out = pages.render("\n".join([
            "# Title", "", "### 1.1 An item", "Text with `code <b>` and **bold** and [a link](other.md).", "",
            "- one", "  - nested *em*", "1. first", "", "```lua", "print(\"<x>\")", "```", "",
            "| A | B |", "|---|---|", "| 1 | 2 |", "", "![shot](feedback/img/x.jpg)"]), "feedback", links)
        self.assertIn('<h2 id="feedback">Title</h2>', out)
        self.assertIn('<h4 id="feedback-1-1-an-item">1.1 An item</h4>', out)
        self.assertIn("<code>code &lt;b&gt;</code>", out)
        self.assertIn("<strong>bold</strong>", out)
        self.assertIn('<a href="#questions">a link</a>', out)
        self.assertIn("<ul><li>one<ul><li>nested <em>em</em></li></ul></li></ul><ol><li>first</li></ol>", out)
        self.assertIn('<pre data-lang="lua"><code>print(&quot;&lt;x&gt;&quot;)</code></pre>', out)
        self.assertIn("<th>A</th>", out)
        self.assertIn('<img alt="shot" src="img/x.jpg">', out)
        self.assertEqual(links["images"], {"feedback/img/x.jpg"})
        self.assertIn("https://github.com/", pages.href("architecture.md", links))

    def test_builds_both_pages(self):
        with tempfile.TemporaryDirectory() as tmp:
            for key in pages.PAGES:
                target = pages.build(key, Path(tmp), "2026-12-02")
                text = (target / "index.html").read_text(encoding="utf-8")
                self.assertTrue(text.startswith("<!DOCTYPE html>"))
                self.assertIn("updated 2026-12-02", text)
            self.assertTrue((Path(tmp) / "mudforge" / "img" / "mudforge-4-4-docked-tile.jpg").exists())


if __name__ == "__main__":
    unittest.main()

"""ART-01: scripts/art/recraft.py asks Recraft for art and keeps what it got (no network here)."""

import io
import json
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts" / "art"))
import recraft  # noqa: E402

from PIL import Image  # noqa: E402


class FakeResponse(io.BytesIO):
    def __enter__(self):
        return self

    def __exit__(self, *args):
        return False


class RecraftTests(unittest.TestCase):
    def folder(self):
        path = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, path)
        return path

    def test_the_token_comes_from_the_environment_then_a_file_outside_the_repo(self):
        home = self.folder()
        self.assertEqual(recraft.token({"RECRAFT_API_TOKEN": " abc \n"}, home), "abc")
        with self.assertRaises(recraft.ArtError):
            recraft.token({}, home)
        key = home / ".config" / "lotj" / "recraft-token"
        key.parent.mkdir(parents=True)
        key.write_text("from-file\n", encoding="utf-8")
        self.assertEqual(recraft.token({}, home), "from-file")

    def test_the_request_carries_the_prompt_and_the_options_but_never_the_token(self):
        body = recraft.request_body("a cockpit", model="recraftv4_1", size="2:1", n=2,
                                    style_id="s-1", colors=["#3c4048", "#d08a2a"])
        self.assertEqual(body["prompt"], "a cockpit")
        self.assertEqual(body["model"], "recraftv4_1")
        self.assertEqual(body["size"], "2:1")
        self.assertEqual(body["n"], 2)
        self.assertEqual(body["style_id"], "s-1")
        self.assertEqual(body["controls"]["colors"], [{"rgb": [60, 64, 72]}, {"rgb": [208, 138, 42]}])
        self.assertNotIn("style_id", recraft.request_body("x"))
        self.assertNotIn("controls", recraft.request_body("x"))

    def test_generate_posts_with_the_bearer_header_and_saves_each_image_and_a_manifest(self):
        out = self.folder()
        png = io.BytesIO()
        Image.new("RGB", (4, 2), (10, 20, 30)).save(png, "PNG")
        calls = []

        def opener(req, timeout=None):
            calls.append(req)
            if req.full_url.endswith("/images/generations"):
                payload = {"created": 1, "credits": 40,
                           "data": [{"image_id": "img-1", "url": "https://img.example/1.png"}]}
                return FakeResponse(json.dumps(payload).encode())
            return FakeResponse(png.getvalue())

        saved = recraft.generate("a cockpit", out, "secret-token", name="neutral", opener=opener)
        post = calls[0]
        self.assertEqual(post.get_method(), "POST")
        self.assertEqual(post.get_header("Authorization"), "Bearer secret-token")
        self.assertEqual(json.loads(post.data)["prompt"], "a cockpit")
        self.assertEqual([p.name for p in saved], ["neutral-1.png"])
        manifest = json.loads((out / "manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest[0]["file"], "neutral-1.png")
        self.assertEqual(manifest[0]["image_id"], "img-1")
        self.assertEqual(manifest[0]["credits"], 40)
        self.assertEqual(manifest[0]["prompt"], "a cockpit")
        self.assertNotIn("secret-token", (out / "manifest.json").read_text(encoding="utf-8"))

    def test_a_vector_answer_is_kept_as_svg(self):
        out = self.folder()

        def opener(req, timeout=None):
            if req.full_url.endswith("/images/generations"):
                return FakeResponse(json.dumps({"credits": 80, "data": [{"image_id": "v", "url": "https://img.example/v.svg"}]}).encode())
            return FakeResponse(b"<svg xmlns='http://www.w3.org/2000/svg'/>")

        saved = recraft.generate("a strut", out, "t", name="strut", model="recraftv4_1_vector", opener=opener)
        self.assertEqual(saved[0].suffix, ".svg")

    def test_an_api_error_names_the_status_without_the_token(self):
        import urllib.error

        def opener(req, timeout=None):
            raise urllib.error.HTTPError(req.full_url, 401, "Unauthorized", {}, io.BytesIO(b'{"code":"bad"}'))

        with self.assertRaises(recraft.ArtError) as caught:
            recraft.generate("x", self.folder(), "secret-token", opener=opener)
        self.assertIn("401", str(caught.exception))
        self.assertNotIn("secret-token", str(caught.exception))

    def test_the_chroma_key_makes_the_canopy_glass_transparent(self):
        folder = self.folder()
        source = folder / "frame.png"
        image = Image.new("RGB", (4, 1), (0, 255, 0))
        image.putpixel((0, 0), (80, 80, 90))     # hull
        image.putpixel((1, 0), (20, 240, 30))    # glass, a little off the key
        image.putpixel((2, 0), (110, 200, 100))  # anti-aliased edge: half see-through
        image.save(source)
        out = recraft.chroma_key(source, folder / "frame-cut.png", key="#00ff00")
        pixels = Image.open(out).convert("RGBA")
        self.assertEqual(pixels.getpixel((0, 0))[3], 255, "the hull stays")
        self.assertEqual(pixels.getpixel((1, 0))[3], 0, "the glass goes")
        self.assertEqual(pixels.getpixel((3, 0))[3], 0)
        self.assertTrue(0 < pixels.getpixel((2, 0))[3] < 255, "an edge pixel fades")
        self.assertLess(pixels.getpixel((2, 0))[1], 200, "and loses the green spill")

    def test_the_chroma_key_takes_the_green_glow_off_the_metal_that_stays(self):
        folder = self.folder()
        source = folder / "strut.png"
        Image.new("RGB", (1, 1), (90, 120, 95)).save(source)  # grey strut lit by the green glass
        out = recraft.chroma_key(source, folder / "strut-cut.png")
        r, g, b, a = Image.open(out).convert("RGBA").getpixel((0, 0))
        self.assertEqual(a, 255, "the strut stays")
        self.assertEqual((r, g, b), (90, 95, 95), "its green is brought down to its other channels")

    def test_the_auto_key_cuts_the_glass_colour_it_finds_in_the_middle(self):
        folder = self.folder()
        source = folder / "teal.png"
        image = Image.new("RGB", (10, 10), (20, 110, 120))   # teal glass, not the green asked for
        for x in range(10):
            image.putpixel((x, 0), (200, 200, 205))           # white hull along the top
        image.putpixel((0, 5), (70, 120, 130))                # a soft edge
        image.save(source)
        out = recraft.chroma_key(source, folder / "teal-cut.png", key="auto")
        pixels = Image.open(out).convert("RGBA")
        self.assertEqual(pixels.getpixel((5, 5))[3], 0, "the glass goes")
        self.assertEqual(pixels.getpixel((5, 0)), (200, 200, 205, 255), "the hull stays as it was")
        self.assertTrue(0 < pixels.getpixel((0, 5))[3] < 255, "an edge fades")

    def test_despill_takes_the_green_cast_off_the_frame_the_auto_key_keeps(self):
        folder = self.folder()
        source = folder / "cast.png"
        image = Image.new("RGB", (10, 10), (20, 110, 120))
        image.putpixel((0, 0), (90, 160, 100))                # grey metal lit green by the glass
        image.putpixel((1, 0), (40, 60, 200))                 # a blue light, no green in it
        image.save(source)
        out = recraft.chroma_key(source, folder / "cast-cut.png", key="auto", despill=True)
        pixels = Image.open(out).convert("RGBA")
        self.assertEqual(pixels.getpixel((0, 0)), (90, 100, 100, 255), "green no brighter than red or blue")
        self.assertEqual(pixels.getpixel((1, 0)), (40, 60, 200, 255), "other colours stay")
        self.assertEqual(pixels.getpixel((5, 5))[3], 0, "the glass still goes")


if __name__ == "__main__":
    unittest.main()

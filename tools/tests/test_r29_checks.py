"""Run 29 (lead): every check in tools/r29/checks.py seen red once on a made-up bad input, and green on a good one."""
import json
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "r29"))
import checks  # noqa: E402


def native_sprite(seed: int = 1, w: int = 40, h: int = 60) -> Image.Image:
    rng = np.random.default_rng(seed)
    a = np.zeros((h, w, 4), dtype=np.uint8)
    a[..., :3] = rng.integers(0, 6, (h, w, 1)) * 40  # 6 tones, changing almost every pixel
    a[..., 3] = 255
    return Image.fromarray(a, "RGBA")


class R29Checks(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp())

    def test_pixel_step_red_on_an_upscale_green_on_native(self) -> None:
        good = native_sprite()
        bad = good.resize((good.width * 3, good.height * 3), Image.NEAREST)
        good.save(self.tmp / "good.png")
        bad.save(self.tmp / "bad.png")
        res = checks.Result()
        checks.check_sprites([self.tmp / "good.png", self.tmp / "bad.png"], res)
        fails = [r["what"] for r in res.rows if r["check"] == "pixel-step"]
        self.assertEqual(len(fails), 1)
        self.assertTrue(fails[0].endswith("bad.png"))

    def test_gold_reserve_red_outside_a_parry_tell(self) -> None:
        im = native_sprite()
        a = np.asarray(im).copy()
        a[5:9, 5:9, :3] = (0xFF, 0xC9, 0x34)
        Image.fromarray(a, "RGBA").save(self.tmp / "robe.png")
        Image.fromarray(a, "RGBA").save(self.tmp / "parry_tell.png")
        res = checks.Result()
        checks.check_sprites([self.tmp / "robe.png", self.tmp / "parry_tell.png"], res)
        gold = [r["what"] for r in res.rows if r["check"] == "gold-reserve"]
        self.assertEqual(len(gold), 1)
        self.assertTrue(gold[0].endswith("robe.png"))

    def test_spec_red_when_built_is_over_by_a_quarter(self) -> None:
        data = self.tmp / "boss.json"
        data.write_text(json.dumps({"moves": {"volley": {"count": 8, "waves": 3}}, "p1_moves": ["a", "b"],
                                    "r29_spec": {"moves": {"volley": {"waves": 1}}}}), encoding="utf-8")
        spec = self.tmp / "spec.json"
        rel = str(data)
        spec.write_text(json.dumps({"bosses": {"b": {"data": rel, "items": [
            {"name": "volley", "product": ["moves.volley.count", "moves.volley.waves"], "spec": 5}]}}}), encoding="utf-8")
        res = checks.Result()
        checks.check_spec(res, spec)
        self.assertEqual(res.fails, 1)  # 24 vs 5
        spec.write_text(json.dumps({"bosses": {"b": {"data": rel, "on_side": "r29_spec", "items": [
            {"name": "volley", "product": ["moves.volley.count", "moves.volley.waves"], "spec": 7}]}}}), encoding="utf-8")
        res = checks.Result()
        checks.check_spec(res, spec)
        self.assertEqual(res.fails, 0)  # the ON side: 8 x 1 vs 7 = 1.14x

    def _frame(self, bg: int, hero: int) -> np.ndarray:
        img = np.full((360, 640, 3), bg, dtype=np.uint8)
        img[::2, ::3] = bg + 6  # a textured painting
        img[272:320, 306:334] = (hero, hero, hero + 4)
        return img

    def test_value_separation_red_when_he_sinks(self) -> None:
        self.assertLess(checks.value_separation(self._frame(60, 66), (320, 320)), 25)
        self.assertGreaterEqual(checks.value_separation(self._frame(60, 140), (320, 320)), 25)

    def test_frames_sticker_prop_and_repeat_red(self) -> None:
        img = self._frame(60, 140)
        img[300:320, 100:130] = (230, 120, 40)  # a bright orange stump on a dark painting
        Image.fromarray(img).save(self.tmp / "f.png")
        sprites = [{"kind": "prop", "texture": "res://stump.png", "rect": [100, 300, 130, 320], "name": "stump"},
                   {"kind": "building", "texture": "res://house.png", "rect": [400, 100, 480, 200]},
                   {"kind": "building", "texture": "res://house.png", "rect": [500, 100, 580, 200]}]
        (self.tmp / "frames.json").write_text(json.dumps({"frames": [{"file": "f.png", "hero_screen": [320, 320], "stop": "a",
                                                                      "sprites": sprites}]}), encoding="utf-8")
        res = checks.Result()
        checks.check_frames([self.tmp], res)
        kinds = sorted(r["check"] for r in res.rows if r["level"] == "FAIL")
        self.assertEqual(kinds, ["repeat-in-view", "sticker-props"])

    def test_sequence_drop_red_at_two(self) -> None:
        p = self.tmp / "critic.json"
        p.write_text(json.dumps({"scenes": [{"name": "forest", "score": 4}, {"name": "yard", "score": 2}, {"name": "hall", "score": 3}]}))
        res = checks.Result()
        checks.check_sequence(p, res)
        self.assertEqual(res.fails, 1)

    def test_line_tells_only_warn(self) -> None:
        old = checks.LINES_PATH
        checks.LINES_PATH = self.tmp / "lines.json"
        checks.LINES_PATH.write_text(json.dumps({"lines": {
            "a": {"who": "seren", "text": "{name}. Cairnspire. A second chance. Spar with me first."},
            "b": {"who": "seren", "text": "{name}! Run!"}}}), encoding="utf-8")
        try:
            res = checks.Result()
            checks.check_lines(res)
        finally:
            checks.LINES_PATH = old
        self.assertEqual(res.fails, 0)
        found = " ".join(r["detail"] for r in res.rows)
        for tell in ("theme", "fragments", "instruction", "{name}"):
            self.assertIn(tell, found)


if __name__ == "__main__":
    unittest.main()

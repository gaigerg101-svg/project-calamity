"""Tests for tools/pixel_lint.py using synthetic images. Run:

    python -m unittest discover -s tools/tests -v
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parent.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))

import pixel_lint as pl  # noqa: E402

PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
MASTER = [tuple(int(m["hex"][i:i + 2], 16) for i in (1, 3, 5)) for m in PAL["master"]]
BT = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in PAL["biomes"]["belltower"]]
YARD = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in PAL["biomes"]["yard"]]
INK, CLOTH, SKIN = MASTER[0], MASTER[2], MASTER[8]
# The hero cell comes from the lint rules (80 x 64 since Day 01), so the synthetic frames follow it.
CELL_W, CELL_H = json.loads((TOOLS / "lint_rules.json").read_text(encoding="utf-8"))["folders"]["hero"]["cell"]


def noise_image(w: int, h: int, colours: list[tuple[int, int, int]], seed: int = 0) -> Image.Image:
    """Opaque native-scale image with plenty of 1 px runs (so its GCD is 1)."""
    rng = np.random.default_rng(seed)
    idx = rng.integers(0, len(colours), size=(h, w))
    arr = np.array(colours, dtype=np.uint8)[idx]
    rgba = np.dstack([arr, np.full((h, w), 255, np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def figure(feet_y: int, extra: tuple[int, int] | None = None) -> Image.Image:
    """One hero cell (CELL_W x CELL_H): 1 px ink outline, cloth body, skin head, feet on row feet_y."""
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    px = im.load()
    top = feet_y - 30
    dx = (CELL_W - 64) // 2  # the body sits in the middle of the cell
    for y in range(top, feet_y + 1):
        for x in range(24 + dx, 41 + dx):
            edge = x in (24 + dx, 40 + dx) or y in (top, feet_y)
            px[x, y] = INK + (255,) if edge else (SKIN + (255,) if y < top + 8 else CLOTH + (255,))
    px[30 + dx, top + 12] = INK + (255,)  # a 1 px detail so run lengths are never all equal
    if extra:
        px[extra[0], extra[1]] = MASTER[22] + (255,)
    return im


def strip(frames: list[Image.Image]) -> Image.Image:
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out


def sidecar(path: Path, frame: int, n: int, **extra) -> None:
    side = {"frames": [{"frame": {"x": i * frame, "y": 0, "w": frame, "h": CELL_H}} for i in range(n)]}
    side.update(extra)
    path.with_suffix(".json").write_text(json.dumps(side), encoding="utf-8")


class LintBase(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="pixlint_"))
        self.root = self.tmp / "approved"
        self.cfg = pl.Config()

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)

    def put(self, rel: str, im: Image.Image) -> Path:
        p = self.root / rel
        p.parent.mkdir(parents=True, exist_ok=True)
        im.save(p)
        return p

    def lint(self, p: Path) -> pl.Result:
        return pl.lint_file(p, self.cfg)

    def checks(self, r: pl.Result) -> set[str]:
        return {p.check for p in r.problems}


class TestStatic(LintBase):
    def test_clean_native_passes(self) -> None:
        r = self.lint(self.put("hero/idle.png", figure(50)))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])

    def test_clean_native_bg_noise_passes(self) -> None:
        r = self.lint(self.put("bg/belltower/far.png", noise_image(160, 90, BT)))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])

    def test_x2_nearest_upscale_fails_scale(self) -> None:
        native = noise_image(160, 90, BT)
        up = native.resize((320, 180), Image.NEAREST)
        r = self.lint(self.put("bg/belltower/up.png", up))
        self.assertEqual(r.status, "fail")
        self.assertIn("scale", self.checks(r))
        self.assertEqual(pl.pixel_scale(np.array(up)), 2)

    def test_x3_upscale_with_transparent_border_fails_scale(self) -> None:
        native = figure(50)
        up = native.resize((CELL_W * 3, CELL_H * 3), Image.NEAREST)
        shifted = Image.new("RGBA", (CELL_W * 3 + 5, CELL_H * 3 + 3), (0, 0, 0, 0))  # odd transparent padding
        shifted.paste(up, (3, 1))
        self.assertEqual(pl.pixel_scale(np.array(shifted)), 3)

    def test_single_colour_image_is_not_flagged(self) -> None:
        self.assertEqual(pl.pixel_scale(np.array(Image.new("RGBA", (32, 32), MASTER[0] + (255,)))), 1)

    def test_soft_alpha_fails(self) -> None:
        im = figure(50)
        im.putpixel((10, 10), INK + (128,))
        r = self.lint(self.put("hero/soft.png", im))
        self.assertIn("alpha", self.checks(r))
        self.assertEqual(r.status, "fail")

    def test_off_palette_colour_fails(self) -> None:
        im = figure(50)
        im.putpixel((30, 40), (1, 2, 3, 255))
        r = self.lint(self.put("hero/off.png", im))
        self.assertIn("palette", self.checks(r))

    def test_bg_colour_not_allowed_for_sprites(self) -> None:
        im = figure(50)
        im.putpixel((30, 40), BT[5] + (255,))  # a background-only colour in a hero sprite
        r = self.lint(self.put("hero/bgcol.png", im))
        self.assertIn("palette", self.checks(r))

    def test_biome_aware_palette(self) -> None:
        ok = self.lint(self.put("bg/belltower/ok.png", noise_image(64, 64, BT)))
        self.assertEqual(ok.status, "ok", [p.message for p in ok.problems])
        wrong = self.lint(self.put("bg/belltower/wrong.png", noise_image(64, 64, YARD, seed=3)))
        self.assertEqual(wrong.status, "fail")
        self.assertIn("palette", self.checks(wrong))
        # the same yard colours are fine in a yard folder, or with a sidecar biome
        fine = self.lint(self.put("bg/yard/fine.png", noise_image(64, 64, YARD, seed=3)))
        self.assertEqual(fine.status, "ok", [p.message for p in fine.problems])
        p = self.put("bg/belltower/sidecar.png", noise_image(64, 64, YARD, seed=4))
        p.with_suffix(".json").write_text(json.dumps({"biome": "yard"}), encoding="utf-8")
        self.assertEqual(self.lint(p).status, "ok")

    def test_size_budgets(self) -> None:
        big_bg = self.lint(self.put("bg/belltower/huge.png", noise_image(2600, 100, BT)))
        self.assertIn("size", self.checks(big_bg))
        ui = self.lint(self.put("ui/too_big.png", noise_image(641, 100, MASTER)))
        self.assertIn("size", self.checks(ui))
        hero = self.lint(self.put("hero/odd.png", noise_image(65, 64, MASTER)))
        self.assertIn("size", self.checks(hero))
        fx = self.lint(self.put("fx/boss.png", noise_image(640, 321, MASTER)))
        self.assertIn("size", self.checks(fx))
        fx_ok = self.lint(self.put("fx/small.png", noise_image(96, 24, MASTER)))
        self.assertEqual(fx_ok.status, "ok", [p.message for p in fx_ok.problems])

    def test_exempt_file_is_reported_not_failed(self) -> None:
        im = figure(50)
        im.putpixel((10, 10), INK + (100,))  # would fail alpha
        p = self.put("hero/legacy.png", im)
        p.with_suffix(".json").write_text(json.dumps({"exempt": "pixel-ok: painted cutscene still"}), encoding="utf-8")
        r = self.lint(p)
        self.assertEqual(r.status, "exempt")
        self.assertIn("painted cutscene", r.exempt_reason)
        out = subprocess.run([sys.executable, str(TOOLS / "pixel_lint.py"), str(self.root)], capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("EXEMPT", out.stdout)

    def test_exempt_field_without_pixel_ok_does_not_exempt(self) -> None:
        im = figure(50)
        im.putpixel((10, 10), INK + (100,))
        p = self.put("hero/legacy2.png", im)
        p.with_suffix(".json").write_text(json.dumps({"exempt": "because I said so"}), encoding="utf-8")
        self.assertEqual(self.lint(p).status, "fail")


class TestAnimation(LintBase):
    def make_strip(self, name: str, feet: list[int], anim: str | None = None, extras=None) -> Path:
        frames = [figure(f, extra=(extras or {}).get(i)) for i, f in enumerate(feet)]
        p = self.put(f"hero/{name}.png", strip(frames))
        kw = {}
        if anim:
            kw["animations"] = {anim: {"from": 0, "to": len(feet) - 1}}
        sidecar(p, CELL_W, len(feet), **kw)
        return p

    def test_stable_baseline_passes(self) -> None:
        r = self.lint(self.make_strip("run_ok", [50, 51, 50, 49, 50, 51]))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])

    def test_three_pixel_baseline_jump_fails(self) -> None:
        r = self.lint(self.make_strip("run_bad", [50, 50, 53, 50, 50, 50]))
        self.assertEqual(r.status, "fail")
        self.assertIn("baseline", self.checks(r))

    def test_jump_animation_may_move(self) -> None:
        r = self.lint(self.make_strip("jump_arc", [50, 44, 38, 44, 50], anim="jump"))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])
        r2 = self.lint(self.make_strip("midair_loop", [50, 44, 38, 44, 50]))  # 'air' in the name
        self.assertEqual(r2.status, "ok", [p.message for p in r2.problems])

    def test_flicker_single_frame_pixel_fails(self) -> None:
        r = self.lint(self.make_strip("idle_flicker", [50, 50, 50, 50], extras={2: (55, 10)}))
        self.assertEqual(r.status, "fail")
        self.assertIn("flicker", self.checks(r))

    def test_isolated_pixel_that_persists_is_not_flicker(self) -> None:
        r = self.lint(self.make_strip("idle_spark", [50, 50, 50, 50], extras={1: (55, 10), 2: (55, 10)}))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])

    def test_no_sidecar_means_no_animation_check(self) -> None:
        frames = [figure(50), figure(53)]
        r = self.lint(self.put("hero/nosidecar.png", strip(frames)))
        self.assertEqual(r.status, "ok", [p.message for p in r.problems])

    def test_aseprite_frame_tags(self) -> None:
        p = self.put("hero/tags.png", strip([figure(50), figure(50), figure(57), figure(40)]))
        side = {
            "frames": [{"frame": {"x": i * CELL_W, "y": 0, "w": CELL_W, "h": CELL_H}} for i in range(4)],
            "meta": {"frameTags": [{"name": "idle", "from": 0, "to": 1}, {"name": "jump", "from": 2, "to": 3}]},
        }
        p.with_suffix(".json").write_text(json.dumps(side), encoding="utf-8")
        self.assertEqual(self.lint(p).status, "ok")


class TestCli(LintBase):
    def run_cli(self, *args: str) -> subprocess.CompletedProcess:
        return subprocess.run([sys.executable, str(TOOLS / "pixel_lint.py"), *args], capture_output=True, text=True)

    def test_exit_codes_and_json(self) -> None:
        self.put("hero/good.png", figure(50))
        out = self.run_cli(str(self.root))
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr)
        self.assertIn("1 files, 1 ok, 0 failed", out.stdout)
        up = noise_image(40, 40, MASTER).resize((80, 80), Image.NEAREST)
        self.put("fx/bad.png", up)
        out = self.run_cli(str(self.root))
        self.assertEqual(out.returncode, 1)
        self.assertIn("FAIL", out.stdout)
        self.assertIn("[scale]", out.stdout)
        js = self.run_cli(str(self.root), "--json")
        data = json.loads(js.stdout)
        self.assertEqual(data["failed"], 1)
        self.assertEqual(js.returncode, 1)
        q = self.run_cli(str(self.root), "--quiet")
        self.assertNotIn("pixel_lint:", q.stdout)
        self.assertEqual(self.run_cli(str(self.tmp / "nope")).returncode, 2)

    def test_default_scan_of_repo_is_fast_and_runs(self) -> None:
        out = self.run_cli("--quiet")
        self.assertIn(out.returncode, (0, 1), out.stdout + out.stderr)


class TestPaletteFile(unittest.TestCase):
    def test_palette_structure(self) -> None:
        self.assertEqual(set(PAL), {"version", "master", "ramps", "extended", "biomes", "notes"})
        mh = [m["hex"] for m in PAL["master"]]
        eh = [m["hex"] for m in PAL["extended"]]
        self.assertEqual(len(mh), len(set(mh)))
        self.assertTrue(32 <= len(mh) <= 52, len(mh))  # night 01: school ramps to about 40; night 02: +5 for the Golem, +4 for Desire (art/build_palette.py MASTER_MAX)
        self.assertEqual((len(eh), len(set(eh))), (64, 64))
        self.assertFalse(set(mh) & set(eh))
        for need in ("outline", "hero_skin", "hero_cloth", "ferrum", "sagitta", "arcanum", "umbra", "ichor", "mercy", "hunger", "enemy", "ui"):
            self.assertIn(need, PAL["ramps"])
        for k, v in PAL["ramps"].items():
            self.assertTrue(set(v) <= set(mh), k)
        for need in ("belltower", "yard", "dream", "gate", "hollow"):
            self.assertIn(need, PAL["biomes"])
        for k, v in PAL["biomes"].items():
            self.assertTrue(set(v) <= set(mh) | set(eh), k)
        png = Image.open(ROOT / "art" / "palette.png").convert("RGB")
        self.assertEqual(png.size, (len(mh), 1))
        self.assertEqual(["#%02x%02x%02x" % png.getpixel((i, 0)) for i in range(len(mh))], mh)


if __name__ == "__main__":
    unittest.main()

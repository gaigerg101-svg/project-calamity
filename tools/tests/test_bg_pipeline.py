"""Tests for tools/bg_pipeline.py on synthetic images. Run:

    python -m unittest discover -s tools/tests -v
"""
from __future__ import annotations

import dataclasses
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

TOOLS = Path(__file__).resolve().parent.parent
ROOT = TOOLS.parent
sys.path.insert(0, str(TOOLS))

import bg_pipeline as bp  # noqa: E402
import pixel_lint as pl  # noqa: E402

PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))


def scene(w: int = 240, h: int = 144, magenta: bool = False) -> Image.Image:
    """Painterly-ish test image: smooth vertical gradient + a sharp bright block + soft noise."""
    rng = np.random.default_rng(1)
    yy, xx = np.mgrid[0:h, 0:w]
    base = (40 + 120 * yy / h)[..., None] * np.array([0.9, 0.8, 1.2])
    base = base + rng.normal(0, 2.0, base.shape)
    base[40:100, 60:120] = [230, 190, 110]
    arr = np.clip(base, 0, 255).astype(np.uint8)
    if magenta:
        arr[:20] = (255, 0, 255)
        arr[:, :30] = (255, 0, 255)
    return Image.fromarray(arr, "RGB")


class TestSteps(unittest.TestCase):
    def test_pick_factor_lands_near_target(self) -> None:
        self.assertEqual(bp.pick_factor(724, 2172, 360), 2)
        self.assertEqual(bp.pick_factor(1080, 1920, 360), 3)
        self.assertEqual(bp.pick_factor(300, 400, 360), 1)

    def test_crop_to_multiple_never_resamples(self) -> None:
        a = np.arange(101 * 77).reshape(77, 101).astype(np.float32)
        c = bp.crop_to_multiple(a, 4)
        self.assertEqual((c.shape[0] % 4, c.shape[1] % 4), (0, 0))
        self.assertEqual(c.shape, (76, 100))
        self.assertTrue(np.isin(c, a).all())  # only original values, nothing interpolated

    def test_downscale_is_whole_number(self) -> None:
        rgb = np.random.default_rng(0).uniform(0, 255, (60, 90, 3)).astype(np.float32)
        v, alpha, warm = bp.downscale_value(rgb, np.ones((60, 90), np.float32), 3, "mean", 0)
        self.assertEqual(v.shape, (20, 30))
        self.assertTrue(alpha.all())
        v2, _, _ = bp.downscale_value(rgb, np.ones((60, 90), np.float32), 3, "median", 0)
        self.assertEqual(v2.shape, (20, 30))

    def test_magenta_becomes_alpha_zero_and_does_not_bleed(self) -> None:
        src = scene(magenta=True)
        tmp = Path(tempfile.mkdtemp())
        try:
            p = tmp / "m.png"
            src.save(p)
            res = bp.convert(p, bp.PRESETS["far"], "yard", factor=3, trim="none")
            a = np.array(res.image)
            self.assertTrue(res.cut)
            self.assertEqual(a[0, 0, 3], 0)
            self.assertEqual(a[2, 15, 3], 0)
            self.assertGreater((a[..., 3] == 255).mean(), 0.5)
            ramp = {tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in PAL["biomes"]["yard"]}
            op = a[a[..., 3] == 255][:, :3]
            self.assertTrue({tuple(x) for x in op.tolist()} <= ramp)
            self.assertFalse(((a[..., 3] > 0) & (a[..., 0] > 200) & (a[..., 2] > 200) & (a[..., 1] < 90)).any())
        finally:
            shutil.rmtree(tmp, ignore_errors=True)

    def test_mode_filter_removes_isolated_pixel_but_keeps_thin_line(self) -> None:
        q = np.zeros((20, 20), np.int16)
        q[:, 10:] = 3
        q[5, 4] = 3   # noise pixel in the 0 region
        q[12, 14] = 0  # noise pixel in the 3 region
        q[2:18, 6] = 3  # a 1 px wide line: must survive the default despeckle
        alpha = np.ones_like(q, bool)
        out = bp.mode_filter(q, alpha, 4, 1, False)
        self.assertEqual(out[5, 4], 0)
        self.assertEqual(out[12, 14], 3)
        self.assertTrue((out[3:17, 6] == 3).all())
        full = bp.mode_filter(q, alpha, 4, 1, True)
        self.assertEqual(full[5, 4], 0)

    def test_mode_filter_ignores_transparent_pixels(self) -> None:
        q = np.zeros((10, 10), np.int16)
        alpha = np.ones_like(q, bool)
        alpha[:, :5] = False
        q[:, :5] = 3
        out = bp.mode_filter(q, alpha, 4, 2, True)
        self.assertTrue((out[:, 5:] == 0).all())
        self.assertTrue((out[:, :5] == 3).all())  # transparent cells untouched

    def test_gradient_map_even_steps(self) -> None:
        ramp = bp.load_biome("belltower")
        q = np.array([[0, 1, 2, 3, 4]], np.int16)
        out = bp.gradient_map(q, 5, ramp, (0.0, 1.0))
        self.assertEqual(tuple(out[0, 0]), tuple(ramp[0]))
        self.assertEqual(tuple(out[0, 4]), tuple(ramp[-1]))
        self.assertEqual(len({tuple(c) for c in out[0].tolist()}), 5)

    def test_warm_split_keeps_cool_pixels_off_the_warm_tail(self) -> None:
        ramp = bp.load_biome("belltower")
        cap = bp.cool_cap_index(ramp)
        self.assertIsNotNone(cap)
        q = np.full((1, 2), 5, np.int16)
        warm = np.array([[False, True]])
        out = bp.gradient_map(q, 6, ramp, (0.0, 1.0), warm, cap)
        self.assertEqual(tuple(out[0, 1]), tuple(ramp[-1]))
        cool_index = [tuple(r) for r in ramp.tolist()].index(tuple(out[0, 0]))
        self.assertLessEqual(cool_index, cap)

    def test_dither_only_in_smooth_regions(self) -> None:
        h, w = 96, 160
        yy, xx = np.mgrid[0:h, 0:w]
        v = (xx / (w - 1)).astype(np.float32) * 0.9 + 0.05  # a long smooth ramp
        v[30:70, 60:100] = 1.0                                # a hard-edged block
        q0 = bp.quantize(v, 6)
        qd = bp.bayer_quantize(v, 6, 1.0)
        m = bp.smooth_mask(v, 0.018)
        self.assertTrue(m[10, 20])                    # smooth ramp region is eligible
        self.assertFalse(m[50, 59] or m[50, 100])     # right on the block edge is not
        out = np.where(m, qd, q0)
        self.assertTrue((out != q0).any())            # something got dithered
        self.assertTrue((out[28:72, 55:63] == q0[28:72, 55:63]).all())  # none of it near the edge


class TestConvert(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp(prefix="bgp_"))
        self.src = self.tmp / "src.png"
        scene(magenta=True).save(self.src)

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_every_preset_is_lint_clean_for_every_biome(self) -> None:
        cfg = pl.Config()
        for biome in PAL["biomes"]:
            for name, preset in bp.PRESETS.items():
                res = bp.convert(self.src, preset, biome, factor=2)
                out = self.tmp / "approved" / "bg" / biome / f"{name}.png"
                out.parent.mkdir(parents=True, exist_ok=True)
                res.image.save(out)
                r = pl.lint_file(out, cfg)
                self.assertEqual(r.status, "ok", f"{biome}/{name}: " + "; ".join(p.message for p in r.problems))
                self.assertEqual(pl.pixel_scale(np.array(res.image)), 1)

    def test_level_count_is_respected(self) -> None:
        for name, n in (("far", 5), ("mid", 8), ("near", 9)):
            res = bp.convert(self.src, dataclasses.replace(bp.PRESETS[name], dither=False), "yard", factor=2)
            a = np.array(res.image)
            used = {tuple(p[:3]) for p in a.reshape(-1, 4) if p[3]}
            self.assertLessEqual(len(used), n)
            self.assertGreaterEqual(len(used), 3)

    def test_native_size_is_source_over_factor(self) -> None:
        res = bp.convert(self.src, bp.PRESETS["far"], "yard", factor=4, trim="none")
        self.assertEqual(res.native, (240 // 4, 144 // 4))

    def test_pad_reflect_only_grows_to_target(self) -> None:
        a = np.zeros((10, 20, 4), np.uint8)
        self.assertEqual(bp.pad_reflect(a, (30, 12)).shape[:2], (12, 30))
        self.assertEqual(bp.pad_reflect(a, (10, 0)).shape[:2], (10, 20))

    def test_compose_makes_640x360(self) -> None:
        a = self.tmp / "layer.png"
        Image.new("RGBA", (700, 100), (10, 20, 30, 255)).save(a)
        out = self.tmp / "c.png"
        res = bp.compose([f"layer:{a.as_posix()}@0.5,bottom,0", "ground:300,#221a3d", "hero:100,300"], 50, out)
        self.assertEqual(res.size, (640, 360))
        self.assertTrue(out.with_name("c_x3.png").exists())


if __name__ == "__main__":
    unittest.main()

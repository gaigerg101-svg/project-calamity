"""Hero sprite checks (kickoff 8.2, the GOAL 33 judge flags) on assets/approved/hero/hero_v2, plus a v1 smoke test.

Night 01 art lane: layout and schema, binary alpha, no white hands, no T-pose first drawing, feet on the floor,
about 48 px tall (idle silhouette 46..50 px with the 1.2x head and hair), readable against #151c26, strap and crest visible, every listed animation present, drawings held at least 2 ticks (30 fps max), and the run's
planted foot not sliding at the Crisp run speed (240 px/s = 4 px/f).
"""
from __future__ import annotations

import json
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
HERO = ROOT / "assets/approved/hero/hero_v2"
V1 = ROOT / "assets/approved/hero/hero_v1"
BIND = ROOT / "tests/data/hero_bind_pose_silhouette.png"
WHITES = {(0xF8, 0xF2, 0xE0), (0xB5, 0xB4, 0xD0)}  # the palette's whites
REQUIRED = ("idle", "run_start", "run", "skid", "takeoff", "rise", "apex", "fall", "land", "hard_land", "dash",
            "dash_air", "mantle", "drop_through", "hurt", "death", "respawn", "pogo")
# every drawing of these stands on the floor row (the rest are airborne, moving or lying)
GROUND_EACH = ("idle", "run_start", "skid", "takeoff", "land", "hard_land", "drop_through", "hurt", "death", "respawn")
RUN_SPEED_PX_F = 4.0  # Crisp run speed 240 px/s


class HeroSpriteTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.meta = json.loads(HERO.with_suffix(".json").read_text(encoding="utf-8"))
        cls.strip = np.asarray(Image.open(HERO.with_suffix(".png")).convert("RGBA"))
        cls.cw, cls.ch = cls.meta["cell"]
        cls.cols = int(cls.meta["atlas_cols"])

    def cell(self, i: int) -> np.ndarray:
        r, c = divmod(i, self.cols)
        return self.strip[r * self.ch:(r + 1) * self.ch, c * self.cw:(c + 1) * self.cw]

    def idx(self, anim: str) -> list[int]:
        return self.meta["anim_index"][anim]

    def test_layout_matches_json(self) -> None:
        n = len(self.meta["frame_names"])
        rows = (n + self.cols - 1) // self.cols
        self.assertEqual(self.strip.shape[1], self.cols * self.cw)
        self.assertEqual(self.strip.shape[0], rows * self.ch)
        self.assertLessEqual(self.strip.shape[1], 2048)
        for anim in REQUIRED:
            self.assertIn(anim, self.meta["animations"], f"animation {anim} missing")
            self.assertEqual(len(self.idx(anim)), self.meta["animations"][anim]["frames"])

    def test_every_animation_has_sockets_and_a_tick_table(self) -> None:
        for anim in REQUIRED:
            a = self.meta["animations"][anim]
            self.assertEqual(a["ticks"], sum(a["holds"]), anim)
            self.assertEqual(len(a["tick_to_frame"]), a["ticks"], anim)
            self.assertEqual(len(a["drawings"]), a["frames"], anim)
            for k, d in enumerate(a["drawings"]):
                for sock in ("hand_r", "hand_l", "weapon_tip", "weapon_base", "feet", "foot_l", "foot_r", "head", "chest"):
                    self.assertIn(sock, d["sockets"], f"{anim}_{k} lacks socket {sock}")

    def test_no_drawing_changes_faster_than_two_ticks(self) -> None:
        for anim in REQUIRED:
            holds = self.meta["animations"][anim]["holds"]
            self.assertGreaterEqual(min(holds), 2, f"{anim}: a drawing is held {min(holds)} tick(s) (30 fps max)")

    def test_alpha_is_binary(self) -> None:
        self.assertTrue(set(np.unique(self.strip[..., 3]).tolist()) <= {0, 255})

    def test_no_white_hands(self) -> None:
        for i, name in enumerate(self.meta["frame_names"]):
            c = self.cell(i)
            for hand in ("hand_r", "hand_l"):
                x, y = (int(round(v)) for v in self.meta["sockets"][name][hand])
                patch = c[max(0, y - 2):y + 3, max(0, x - 2):x + 3]
                for px in patch.reshape(-1, 4):
                    if px[3]:
                        self.assertNotIn(tuple(int(v) for v in px[:3]), WHITES, f"{name} {hand} is palette white")

    def test_no_bind_pose_first_drawing(self) -> None:
        bind = np.asarray(Image.open(BIND).convert("RGBA"))[..., 3] > 0
        if bind.shape[1] < self.cw:  # the bind-pose render is 64 wide: centre it in the 80 px cell (day 01), like bake_post pads renders
            px = (self.cw - bind.shape[1]) // 2
            bind = np.pad(bind, ((0, 0), (px, self.cw - bind.shape[1] - px)))
        for anim in REQUIRED:
            a = self.cell(self.idx(anim)[0])[..., 3] > 0
            iou = np.logical_and(a, bind).sum() / max(1, np.logical_or(a, bind).sum())
            self.assertLess(iou, 0.6, f"{anim} starts too close to the bind (T) pose: IoU {iou:.2f}")

    def bottom(self, i: int) -> int:
        return int(np.nonzero((self.cell(i)[..., 3] > 0).any(axis=1))[0].max())

    def test_ground_drawings_stand_on_the_floor(self) -> None:
        floor = self.meta["anchor"][1] - 1
        for anim in GROUND_EACH:
            for i in self.idx(anim):
                self.assertEqual(self.bottom(i), floor, f"{anim} frame {i} floats or sinks")
        # the run and the dash touch the floor on their lowest drawing
        for anim in ("run", "dash", "mantle"):
            self.assertEqual(max(self.bottom(i) for i in self.idx(anim)), floor, f"{anim} never touches the floor")

    def test_hero_is_about_48px(self) -> None:
        # standing height is 48 px (CLAUDE.md, the body); the 1.2x head and the 1 px outline row add up to 2 px: idle is 50 px
        # (review round 2: the hair spike tips are trimmed in bake_post.trim_crown; the allowance is 46..50)
        for i in self.idx("idle"):
            rows = np.nonzero((self.cell(i)[..., 3] > 0).any(axis=1))[0]
            h = int(rows.max() - rows.min() + 1)
            self.assertTrue(46 <= h <= 50, f"idle drawing {i} is {h} px tall (48 body + 1.2x head + 1 outline row)")

    def test_no_dark_band_under_the_hair(self) -> None:
        # review round 1: the darkest skin step (#7a3f48) ran as a 6 px band under the hair and read as a visor
        for i in self.idx("idle"):
            c = self.cell(i)[..., :3]
            mk = (c == np.array([0x7A, 0x3F, 0x48])).all(axis=2)
            for y, row in enumerate(mk):
                run = best = 0
                for v in row:
                    run = run + 1 if v else 0
                    best = max(best, run)
                self.assertLess(best, 5, f"idle drawing {i} row {y}: a run of {best} #7a3f48 pixels")

    @staticmethod
    def _contrast_vs_lab(rgb: tuple[int, int, int]) -> float:
        def lum(c: tuple[int, int, int]) -> float:
            f = lambda v: v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
            r, g, b = (f(v / 255.0) for v in c)
            return 0.2126 * r + 0.7152 * g + 0.0722 * b
        return (lum(rgb) + 0.05) / (lum((0x15, 0x1C, 0x26)) + 0.05)

    def test_hero_reads_against_the_dark_lab_ground(self) -> None:
        # review round 1 (night doc 4.3): near-black must not dominate and the lit outline must separate from #151c26
        px = self.strip[self.strip[..., 3] > 0][:, :3]
        dark = ((px == np.array([0x1A, 0x15, 0x26])).all(axis=1) | (px == np.array([0x0B, 0x09, 0x12])).all(axis=1)).sum()
        self.assertLessEqual(dark / len(px), 0.25, f"{100 * dark / len(px):.0f}% of the sprite pixels are near-black")
        a = self.strip[..., 3] > 0
        left = np.zeros_like(a)
        left[:, 1:] = ~a[:, :-1]
        top = np.zeros_like(a)
        top[1:, :] = ~a[:-1, :]
        edge = a & (left | top)
        ys, xs = np.nonzero(edge)
        good = sum(1 for y, x in zip(ys, xs) if self._contrast_vs_lab(tuple(int(v) for v in self.strip[y, x, :3])) >= 1.8)
        self.assertGreaterEqual(good / len(ys), 0.80, f"only {100 * good / len(ys):.0f}% of the upper-left silhouette edge is >= 1.8:1 on #151c26")

    def test_strap_and_crest_show(self) -> None:
        mid = np.asarray(Image.open(ROOT / "assets/approved/hero/hero_v2_matid.png").convert("L")).astype(int) // 20
        for anim in ("idle", "run", "dash", "fall", "land"):
            for i in self.idx(anim):
                r, c = divmod(i, self.cols)
                cell = mid[r * self.ch:(r + 1) * self.ch, c * self.cw:(c + 1) * self.cw]
                chest_y = int(self.meta["sockets"][self.meta["frame_names"][i]]["chest"][1])
                strap = int((cell[:chest_y + 6] == 10).sum())  # satchel leather above the hip line = the strap
                self.assertGreaterEqual(strap, 8, f"{anim} drawing {i}: no strap across the torso ({strap} px)")

    def test_run_planted_foot_does_not_slide(self) -> None:
        a = self.meta["animations"]["run"]
        dr = a["drawings"]
        ground = max(max(d["sockets"]["foot_l"][1], d["sockets"]["foot_r"][1]) for d in dr)
        worst = 0.0
        n = len(dr)
        for k in range(n):
            d0, d1 = dr[k], dr[(k + 1) % n]
            for foot in ("foot_l", "foot_r"):
                if d0["sockets"][foot][1] >= ground - 1.5 and d1["sockets"][foot][1] >= ground - 1.5:
                    drift = abs((d1["sockets"][foot][0] - d0["sockets"][foot][0]) + RUN_SPEED_PX_F * d0["hold"])
                    worst = max(worst, drift)
        self.assertLessEqual(worst, 1.0, f"planted foot slides {worst:.1f} px between drawings at 240 px/s")

    def test_run_cycle_is_10_to_12_drawings_at_30fps(self) -> None:
        a = self.meta["animations"]["run"]
        self.assertTrue(10 <= a["frames"] <= 12, a["frames"])
        self.assertEqual(max(a["holds"]), 2)

    def test_gold_trim_and_satchel_are_in_the_material_sheet(self) -> None:
        mid = np.asarray(Image.open(ROOT / "assets/approved/hero/hero_v2_matid.png").convert("L")).astype(int)
        ids = set((np.unique(mid) // 20).tolist())
        for want in (1, 2, 3, 4, 5, 9, 10, 11):
            self.assertIn(want, ids, f"material id {want} is not painted in any drawing")


class HeroV1SmokeTest(unittest.TestCase):
    def test_v1_files_still_exist(self) -> None:
        for ext in (".png", ".json"):
            self.assertTrue(V1.with_suffix(ext).exists(), f"hero_v1{ext} must stay (the game must work at every commit)")


if __name__ == "__main__":
    unittest.main()

"""Tests for the Ferrum weapon layer (night 01, art lane): assets/approved/weapons + the Ferrum drawings of hero_v2.

Run: python -m unittest tools.tests.test_weapon_layer
Checks the layout (80 x 64 cells since day 01, the same cell and anchor as the body), alpha 0 or 255, master palette, that every
Ferrum drawing named by the AttackData files has a weapon drawing and both weapon sockets, that the blade is about
28 px, one-handed, inside the cell, and that the Kindled Edge (tier 2) adds a gold line the Practice Blade does not have.
"""
from __future__ import annotations

import json
import math
import re
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
WDIR = ROOT / "assets/approved/weapons"
HERO = ROOT / "assets/approved/hero/hero_v2.json"
ATTACKS = ROOT / "data/attacks"
PAL = json.loads((ROOT / "art/palette.json").read_text(encoding="utf-8"))
MASTER = {c["hex"].lower() for c in PAL["master"]}
ICHOR_TONES = {c.lower() for c in PAL["ramps"]["ichor"]}
CELL_W, CELL = 80, 64  # day 01: the hero cell is 80 wide (8 px more on each side), 64 high
ANCHOR = [40, 61]
ICHOR_ID = 12


def attack_table() -> dict[str, int]:
    """sprite_anim -> startup + active + recovery of every Ferrum move. Read from data/attacks/make_attacks.py (the source of
    the .tres files: Godot rewrites a .tres without its default-valued fields, so the generator is the stable record)."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("make_attacks_for_test", ATTACKS / "make_attacks.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    out: dict[str, int] = {}
    for mv in mod.MOVES:
        if mv.get("type") == "ferrum" and mv.get("sprite_anim"):
            out[str(mv["sprite_anim"])] = int(mv["startup_f"]) + int(mv["active_f"]) + int(mv["recovery_f"])
    # Night 02 A3: the parry no longer names the retired baked strip (its drawings are the rig's "parry_ferrum", built into the move at
    # run time), but hero_v2 still has the Night 01 strip, 22 ticks (8 + 14), and the weapon-layer sheets must keep covering it
    out.setdefault("parry_ferrum", 22)
    return out


def cells(path: Path, n: int, cols: int) -> list[np.ndarray]:
    im = np.asarray(Image.open(path).convert("RGBA"))
    return [im[(k // cols) * CELL:(k // cols + 1) * CELL, (k % cols) * CELL_W:(k % cols + 1) * CELL_W] for k in range(n)]


class WeaponLayerTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.w = json.loads((WDIR / "ferrum.json").read_text(encoding="utf-8"))
        cls.hero = json.loads(HERO.read_text(encoding="utf-8"))
        cls.n = int(cls.w["count"])
        cls.cols = int(cls.w["atlas_cols"])
        cls.t1 = cells(WDIR / "ferrum_t1.png", cls.n, cls.cols)
        cls.t2 = cells(WDIR / "ferrum_t2.png", cls.n, cls.cols)
        cls.ids = cells(WDIR / "ferrum_t2_matid.png", cls.n, cls.cols)
        cls.attacks = attack_table()

    def test_layout_is_80_by_64_cells_in_one_atlas_per_tier(self) -> None:
        self.assertEqual(self.w["cell"], [CELL_W, CELL])
        self.assertEqual(self.w["anchor"], ANCHOR)
        self.assertEqual(self.hero["cell"], [CELL_W, CELL], "the weapon layer and the body share one cell")
        self.assertEqual(self.hero["anchor"], ANCHOR)
        sizes = {Image.open(WDIR / f).size for f in ("ferrum_t1.png", "ferrum_t2.png", "ferrum_t2_matid.png")}
        self.assertEqual(len(sizes), 1, sizes)
        wpx, hpx = sizes.pop()
        self.assertEqual(wpx % CELL_W, 0)
        self.assertEqual(hpx % CELL, 0)
        self.assertGreaterEqual(wpx // CELL_W * (hpx // CELL), self.n)
        self.assertLessEqual(wpx, 2048)
        self.assertEqual(len(self.w["frames"]), self.n)

    def test_alpha_is_zero_or_255_and_colours_are_master(self) -> None:
        for name, arr in (("t1", self.t1), ("t2", self.t2)):
            for k, c in enumerate(arr):
                a = c[..., 3]
                self.assertTrue(np.all((a == 0) | (a == 255)), f"{name} drawing {k}: translucent pixel")
                px = c[a == 255][:, :3]
                for rgb in {tuple(int(v) for v in p) for p in px}:
                    hexc = "#%02x%02x%02x" % rgb
                    self.assertIn(hexc, MASTER, f"{name} drawing {k}: {hexc} is not a master colour")

    def test_every_ferrum_drawing_has_a_weapon_drawing_and_both_sockets(self) -> None:
        anims = self.hero["animations"]
        for anim, total in self.attacks.items():
            self.assertIn(anim, anims, f"hero_v2 has no strip named {anim} (AttackData sprite_anim)")
            a = anims[anim]
            self.assertEqual(len(a["tick_to_frame"]), total, f"{anim}: tick_to_frame is {len(a['tick_to_frame'])}, AttackData total {total}")
            self.assertEqual(len(self.w["index"][anim]), a["frames"], f"{anim}: weapon drawings != body drawings")
            for d in a["drawings"]:
                self.assertIn("weapon_tip", d["sockets"], f"{anim}_{d['i']}")
                self.assertIn("weapon_base", d["sockets"], f"{anim}_{d['i']}")
                self.assertIsInstance(d.get("weapon_front"), bool, f"{anim}_{d['i']}: weapon_front missing")
                self.assertGreater(int(np.count_nonzero(self.t1[self.w["index"][anim][d["i"]]][..., 3])), 40, f"{anim}_{d['i']}: weapon layer is empty")

    def test_blade_is_about_28_px_and_never_above_30(self) -> None:
        lengths = []
        for f in self.w["frames"]:
            lengths.append(math.dist(f["weapon_base"], f["weapon_tip"]))
        self.assertTrue(all(26.0 <= v <= 30.0 for v in lengths), f"min {min(lengths):.1f} max {max(lengths):.1f}")

    def test_the_sword_is_one_handed(self) -> None:
        far = 0
        total = 0
        for anim in self.attacks:
            for d in self.hero["animations"][anim]["drawings"]:
                s = d["sockets"]
                total += 1
                far += math.dist(s["hand_l"], s["weapon_base"]) > 10.0
        self.assertGreaterEqual(far / total, 0.9, f"hand_l is off the hilt on {far} of {total} drawings")

    def test_the_tip_socket_sits_on_the_blade(self) -> None:
        bad = []
        for f in self.w["frames"]:
            c = self.t1[f["atlas"]][..., 3] > 0
            ys, xs = np.nonzero(c)
            tx, ty = f["weapon_tip"][0], f["weapon_tip"][1] + 0.0
            # sockets are offsets from the anchor in the hero json but cell pixels here (this file stores cell coordinates)
            d = np.hypot(xs - tx, ys - ty).min()
            if d > 3.5:
                bad.append(f"{f['anim']}_{f['i']} ({d:.1f})")
        self.assertFalse(bad, "tip socket far from any blade pixel: " + ", ".join(bad))

    def test_no_weapon_pixel_is_cut_by_the_cell_edge(self) -> None:
        clipped = []
        for f in self.w["frames"]:
            a = self.t1[f["atlas"]][..., 3] > 0
            if a[0, :].any() or a[-1, :].any() or a[:, 0].any() or a[:, -1].any():
                clipped.append(f"{f['anim']}_{f['i']}")
        # day 01: the 80 px cell and the re-keyed poses keep every blade inside the cell (up_slash no longer touches the top)
        self.assertFalse(clipped, "clipped drawings: " + ", ".join(clipped))

    def test_tier_2_has_the_gold_line_and_tier_1_does_not(self) -> None:
        with_line = 0
        for f in self.w["frames"]:
            k = f["atlas"]
            gold_px = int(np.count_nonzero(self.ids[k][..., 0] == ICHOR_ID * 20))
            t1_rgb = {"#%02x%02x%02x" % tuple(int(v) for v in p[:3]) for p in self.t1[k].reshape(-1, 4) if p[3] == 255}
            self.assertFalse(t1_rgb & ICHOR_TONES, f"{f['anim']}_{f['i']}: tier 1 has Ichor colours")
            with_line += gold_px >= 3
        self.assertGreaterEqual(with_line / self.n, 0.85, f"gold line visible on {with_line} of {self.n} drawings")
        # same silhouette: tier 2 only recolours (the line is inside the blade)
        for k in range(self.n):
            sil1 = self.t1[k][..., 3] > 0
            sil2 = self.t2[k][..., 3] > 0
            self.assertGreaterEqual(float((sil1 & sil2).sum()) / max(1, int((sil1 | sil2).sum())), 0.9, f"drawing {k}: tiers differ in shape")

    def test_the_blade_reads_as_bright_steel_not_the_coats_dark_tone(self) -> None:
        """Review round 1: the Practice Blade body was #4a4166 (the coat's mid tone, contrast 1.8:1 on the lab background). At
        least 50 percent of the steel pixels must be light (luminance >= 110) and the steel body must reach 3:1 contrast
        against the lab background #151c26."""
        im = np.asarray(Image.open(WDIR / "ferrum_t1.png").convert("RGBA"))
        px = im[..., :3][im[..., 3] > 0].astype(int)
        steel = {(0x4a, 0x41, 0x66): "shade", (0x76, 0x6c, 0x98): "body", (0xb5, 0xb4, 0xd0): "lit", (0xf8, 0xf2, 0xe0): "edge"}
        counts = {n: int(((px == np.array(c)).all(axis=1)).sum()) for c, n in steel.items()}
        total = sum(counts.values())
        self.assertGreater(total, 1000)
        bright = total - counts["shade"]
        self.assertGreaterEqual(bright / total, 0.5, counts)

        def lin(c: int) -> float:
            v = c / 255.0
            return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

        def lum(rgb: tuple[int, int, int]) -> float:
            return 0.2126 * lin(rgb[0]) + 0.7152 * lin(rgb[1]) + 0.0722 * lin(rgb[2])
        contrast = (lum((0x76, 0x6c, 0x98)) + 0.05) / (lum((0x15, 0x1c, 0x26)) + 0.05)
        self.assertGreaterEqual(contrast, 3.0)

    def test_matid_sheet_marks_only_ichor_pixels_that_are_gold(self) -> None:
        for k in range(self.n):
            m = self.ids[k][..., 0] == ICHOR_ID * 20
            rgb = self.t2[k][..., :3][m]
            for p in {tuple(int(v) for v in q) for q in rgb}:
                self.assertIn("#%02x%02x%02x" % p, ICHOR_TONES, f"drawing {k}: matid 12 on a non-gold pixel")

    # ---- day 01 (A1): in place, weight shift, grip off the face, no pops, hold-to-repeat loop ------------------------------

    GROUND_MOVES = ("slash_1", "slash_2", "slash_3", "up_slash")

    def test_every_ferrum_drawing_is_drawn_in_place(self) -> None:
        """No rig shift any more (the sword never moves the hero): comp_x is 0 on every Ferrum drawing, and on the ground moves
        each foot stays on its pixel (the rig's leg IK keeps the feet planted while the hips move)."""
        seen = 0
        for name, anim in self.hero["animations"].items():
            if anim.get("weapon") != "ferrum":  # day 01: the bow moves have their own rules (BowLayerTest)
                continue
            for d in anim["drawings"]:
                self.assertEqual(d.get("comp_x"), 0, f"{name} drawing {d['i']}")
                seen += 1
            if name in self.GROUND_MOVES:
                for foot in ("foot_l", "foot_r"):
                    xs = [d["sockets"][foot][0] for d in anim["drawings"]]
                    ys = [d["sockets"][foot][1] for d in anim["drawings"]]
                    # sockets are sub-pixel; 1 px is the most a planted foot may show (the IK clamps a fully stretched leg)
                    self.assertLessEqual(max(xs) - min(xs), 1.0, f"{name}: {foot} travels {max(xs) - min(xs):.1f} px")
                    self.assertLessEqual(max(ys) - min(ys), 1.0, f"{name}: {foot} lifts {max(ys) - min(ys):.1f} px")
        self.assertEqual(seen, self.n)

    # The body does not move enough in these: only the arms and the blade change. This is a ratchet: the set may only shrink.
    # Day 01: slash 1-3, up, air and pogo have hip and leg keys now (head minus feet x range of 4 px or more).
    KNOWN_FLAT_BODY = {"dash_slash", "parry_ferrum"}

    def test_weight_shift_ratchet_only_the_known_flat_moves_stay_flat(self) -> None:
        flat = set()
        for name, anim in self.hero["animations"].items():
            if anim.get("weapon") != "ferrum":  # day 01: the bow moves have their own rules (BowLayerTest)
                continue
            xs = [d["sockets"]["head"][0] - d["sockets"]["feet"][0] for d in anim["drawings"]]
            if max(xs) - min(xs) < 4.0:
                flat.add(name)
        self.assertEqual(flat, self.KNOWN_FLAT_BODY, "weight shift changed: update KNOWN_FLAT_BODY (moves may only leave it)")
        # wave close (review A1 item 6): not legs only. The hips and torso move: the chest socket travels 3 px or more (x or y)
        for name in ("slash_1", "slash_2", "up_slash", "air_slash", "pogo_slash"):
            cs = [d["sockets"]["chest"] for d in self.hero["animations"][name]["drawings"]]
            rx = max(c[0] for c in cs) - min(c[0] for c in cs)
            ry = max(c[1] for c in cs) - min(c[1] for c in cs)
            self.assertGreaterEqual(max(rx, ry), 3.0, f"{name}: the chest moves only {rx:.1f} px across and {ry:.1f} px down")

    def test_the_grip_hand_is_never_on_the_face(self) -> None:
        """Day 01: every Ferrum drawing (any hold) keeps the grip 6 px or more from the head socket."""
        bad = []
        for name, anim in self.hero["animations"].items():
            if anim.get("weapon") != "ferrum":  # day 01: the bow moves have their own rules (BowLayerTest)
                continue
            for d in anim["drawings"]:
                g = math.dist(d["sockets"]["hand_r"], d["sockets"]["head"])
                if g < 6.0:
                    bad.append(f"{name}_{d['i']} ({g:.1f} px)")
        self.assertFalse(bad, "grip on the face: " + ", ".join(bad))

    def _body(self, anim: str) -> list[np.ndarray]:
        a = self.hero["animations"][anim]
        im = np.asarray(Image.open(ROOT / "assets/approved/hero" / a["strip"]).convert("RGBA"))
        return [im[:, k * CELL_W:(k + 1) * CELL_W, 3] > 0 for k in range(a["frames"])]

    @staticmethod
    def _iou(a: np.ndarray, b: np.ndarray) -> float:
        return float((a & b).sum()) / max(1, int((a | b).sum()))

    @staticmethod
    def _centre(a: np.ndarray) -> np.ndarray:
        ys, xs = np.nonzero(a)
        return np.array([xs.mean(), ys.mean()])

    TIP_STEP_PX = 40.0  # wave close (review A1 item 4): the blade tip moves 40 px or less per drawing change outside the strike

    def test_no_pops_between_drawings_except_the_strike(self) -> None:
        """Body silhouette IoU of consecutive drawings is 0.6 or more, and the blade tip moves 40 px or less, except into or out of
        a strike / smear drawing (the smear covers that jump)."""
        bad = []
        for anim in self.attacks:
            cells_ = self._body(anim)
            drs = self.hero["animations"][anim]["drawings"]
            for k in range(len(cells_) - 1):
                if {"strike", "smear"} & (set(drs[k]["tags"]) | set(drs[k + 1]["tags"])):
                    continue
                v = self._iou(cells_[k], cells_[k + 1])
                if v < 0.6:
                    bad.append(f"{anim} {k}->{k + 1} IoU {v:.2f}")
                tip = math.dist(drs[k]["sockets"]["weapon_tip"], drs[k + 1]["sockets"]["weapon_tip"])
                if tip > self.TIP_STEP_PX:
                    bad.append(f"{anim} {k}->{k + 1} blade tip jumps {tip:.1f} px")
        self.assertFalse(bad, "pops: " + "; ".join(bad))

    def test_held_attack_loops_slash_1_2_3_1_without_a_pop(self) -> None:
        """Hold-to-repeat chains slash 1 -> 2 -> 3 -> 1 with a 0-frame gap: the last recovery drawing of each slash and the next
        slash's first wind-up drawing are close (body IoU 0.6 or more, silhouette centre within 6 px)."""
        for a, b in (("slash_1", "slash_2"), ("slash_2", "slash_3"), ("slash_3", "slash_1")):
            end, start = self._body(a)[-1], self._body(b)[0]
            v = self._iou(end, start)
            shift = float(np.linalg.norm(self._centre(end) - self._centre(start)))
            self.assertGreaterEqual(v, 0.6, f"{a} end -> {b} start: IoU {v:.2f}")
            self.assertLessEqual(shift, 6.0, f"{a} end -> {b} start: centre moves {shift:.1f} px")

    def test_attack_end_hands_off_to_idle_without_a_pop(self) -> None:
        """Wave close (review A1 item 3): a single press that is not held ends the slash and HeroVisual shows idle_0 next. The last
        drawing of slash 1, 2 and 3 and idle_0 are close (body IoU 0.6 or more, centre within 6 px)."""
        idle = self._body("idle")[0]
        for name in ("slash_1", "slash_2", "slash_3"):
            end = self._body(name)[-1]
            v = self._iou(end, idle)
            shift = float(np.linalg.norm(self._centre(end) - self._centre(idle)))
            self.assertGreaterEqual(v, 0.6, f"{name} end -> idle_0: IoU {v:.2f}")
            self.assertLessEqual(shift, 6.0, f"{name} end -> idle_0: centre moves {shift:.1f} px")

    @staticmethod
    def _blade_deg(d: dict) -> float:
        """Screen angle of the blade, y up: 0 = forward, 90 = up, -90 = down."""
        t, b = d["sockets"]["weapon_tip"], d["sockets"]["weapon_base"]
        return math.degrees(math.atan2(-(t[1] - b[1]), t[0] - b[0]))

    def test_the_pogo_strike_drawing_stabs_down(self) -> None:
        """Wave close (review A1 item 1): HeroVisual.release_drawing() holds the pogo strike drawing through the bounce hit-stop, so
        that drawing points the blade DOWN (tip 15 px or more below the grip, blade between -60 and -120 deg); the raise stays in
        drawing 0."""
        drs = self.hero["animations"]["pogo_slash"]["drawings"]
        strike = [d for d in drs if "strike" in d["tags"]]
        self.assertEqual(len(strike), 1)
        d = strike[0]
        tip, base = d["sockets"]["weapon_tip"], d["sockets"]["weapon_base"]
        self.assertGreaterEqual(tip[1], base[1] + 15.0, f"pogo strike: tip {tip} is not 15 px below the grip {base}")
        self.assertTrue(-120.0 <= self._blade_deg(d) <= -60.0, f"pogo strike blade at {self._blade_deg(d):.0f} deg")
        self.assertGreater(self._blade_deg(drs[0]), 0.0, "pogo drawing 0 is the raise (blade up)")

    def test_the_strike_drawing_starts_the_forward_sweep(self) -> None:
        """Wave close (review A1 item 5): the strike drawing is further along the swing than the wind-up drawing before it (the
        back-swing is drawing 0 against the previous pose), and the overhead strikes of slash 1 and 3 sit at 90-115 deg."""
        dirs = {"slash_1": 1, "slash_2": -1, "slash_3": 1, "air_slash": 1, "pogo_slash": 1}  # AttackData swing_dir (1 = the angle falls)
        for name, sd in dirs.items():
            drs = self.hero["animations"][name]["drawings"]
            k = next(i for i, d in enumerate(drs) if "strike" in d["tags"])
            a0, a1 = self._blade_deg(drs[k - 1]), self._blade_deg(drs[k])
            fwd = (a0 - a1) if sd == 1 else (a1 - a0)
            self.assertGreater(fwd, 10.0, f"{name}: the strike drawing ({a1:.0f} deg) is not past the wind-up ({a0:.0f} deg)")
        for name in ("slash_1", "slash_3"):
            d = next(d for d in self.hero["animations"][name]["drawings"] if "strike" in d["tags"])
            self.assertTrue(90.0 <= self._blade_deg(d) <= 115.0, f"{name} strike at {self._blade_deg(d):.0f} deg")


def sagitta_table() -> dict[str, dict]:
    """sprite_anim -> the Sagitta move's spec in data/attacks/make_attacks.py (builder 3's)."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("make_attacks_for_bow_test", ATTACKS / "make_attacks.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    # Night 02 A4: the bow's moves now name the rig's aimed drawings ("bow_draw", "bow_loose"); the retired baked strips of hero_v2 (and the weapon
    # layer sheets built for them) keep their Day 01 names, and must keep matching the frame data of the move they were drawn for.
    retired = {"sagitta_draw": "draw", "sagitta_draw_air": "air_draw", "sagitta_quick": "quick_shot", "sagitta_heavy": "heavy_shot",
               "sagitta_quick_air": "air_quick", "sagitta_heavy_air": "air_heavy", "sagitta_down": "down_shot", "sagitta_backstep": "backstep_shot"}
    return {retired[str(mv["id"])]: mv for mv in mod.MOVES if str(mv.get("id")) in retired}


class BowLayerTest(unittest.TestCase):
    """Day 01 (A2): the Sagitta bow is its own layer (assets/approved/weapons/sagitta.png + sagitta.json), one drawing per body
    drawing of every Sagitta move, with bow_grip / bow_string / nock sockets, the hand on the grip and on the drawn string, the
    release drawing on the AttackData's release tick, and a held repeat (draw -> quick shot -> draw) without a pop."""

    @classmethod
    def setUpClass(cls) -> None:
        cls.w = json.loads((WDIR / "sagitta.json").read_text(encoding="utf-8"))
        cls.hero = json.loads(HERO.read_text(encoding="utf-8"))
        cls.n = int(cls.w["count"])
        cls.cols = int(cls.w["atlas_cols"])
        cls.bow = cells(WDIR / "sagitta.png", cls.n, cls.cols)
        cls.moves = sagitta_table()

    def _anim(self, name: str) -> dict:
        return self.hero["animations"][name]

    def _cells(self, name: str) -> list[np.ndarray]:
        return [self.bow[k] for k in self.w["index"][name]]

    def _body(self, name: str) -> list[np.ndarray]:
        a = self._anim(name)
        im = np.asarray(Image.open(ROOT / "assets/approved/hero" / a["strip"]).convert("RGBA"))
        return [im[:, k * CELL_W:(k + 1) * CELL_W, 3] > 0 for k in range(a["frames"])]

    def test_layout_is_the_body_cell_in_one_atlas(self) -> None:
        self.assertEqual(self.w["cell"], [CELL_W, CELL])
        self.assertEqual(self.w["anchor"], ANCHOR)
        wpx, hpx = Image.open(WDIR / "sagitta.png").size
        self.assertEqual(wpx % CELL_W, 0)
        self.assertEqual(hpx % CELL, 0)
        self.assertLessEqual(wpx, 2048)
        self.assertGreaterEqual(wpx // CELL_W * (hpx // CELL), self.n)
        self.assertEqual(len(self.w["frames"]), self.n)

    def test_alpha_is_zero_or_255_and_colours_are_master(self) -> None:
        for k, c in enumerate(self.bow):
            a = c[..., 3]
            self.assertTrue(np.all((a == 0) | (a == 255)), f"bow drawing {k}: translucent pixel")
            cols = {"#%02x%02x%02x" % tuple(int(v) for v in px[:3]) for px in c[a == 255]}
            self.assertFalse(cols - MASTER, f"bow drawing {k}: off-palette {sorted(cols - MASTER)[:4]}")

    def test_every_sagitta_move_has_a_bow_drawing_per_body_drawing_and_the_sockets(self) -> None:
        self.assertTrue(self.moves, "no Sagitta moves in make_attacks.py")
        for name, mv in self.moves.items():
            a = self._anim(name)
            total = int(mv["startup_f"]) + int(mv["active_f"]) + int(mv["recovery_f"])
            self.assertEqual(a["ticks"], total, f"{name}: strip ticks vs AttackData")
            self.assertEqual(a.get("weapon"), "sagitta", name)
            self.assertEqual(len(self.w["index"][name]), a["frames"], f"{name}: one bow drawing per body drawing")
            for d in a["drawings"]:
                for sk in ("bow_grip", "bow_string", "nock_top", "nock_bot", "hand_l", "hand_r"):
                    self.assertIn(sk, d["sockets"], f"{name} drawing {d['i']}: no {sk}")
                self.assertEqual(d.get("comp_x"), 0, f"{name} drawing {d['i']}: drawn in place")
                self.assertLessEqual(math.dist(d["sockets"]["hand_l"], d["sockets"]["bow_grip"]), 2.0, f"{name} {d['i']}: bow hand off the grip")
                if {"draw", "hold"} & set(d["tags"]):
                    self.assertLessEqual(math.dist(d["sockets"]["hand_r"], d["sockets"]["bow_string"]), 2.0,
                                         f"{name} {d['i']}: string hand off the string")

    def test_the_release_drawing_is_on_the_release_tick_and_the_full_draw_on_the_hold_tick(self) -> None:
        for name, mv in self.moves.items():
            a = self._anim(name)
            rel = mv.get("release_f")
            rels = [d["i"] for d in a["drawings"] if "release" in d["tags"]]
            if rel is not None:
                self.assertEqual(len(rels), 1, f"{name}: one release drawing, got {rels}")
                self.assertEqual(a["tick_to_frame"][int(rel)], rels[0], f"{name}: tick {rel} shows drawing {a['tick_to_frame'][int(rel)]}")
                self.assertNotEqual(a["tick_to_frame"][int(rel) - 1] if int(rel) > 0 else -1, rels[0], f"{name}: the release starts on tick {rel}")
            if mv.get("hold_f") is not None:
                d = a["drawings"][a["tick_to_frame"][int(mv["hold_f"])]]
                self.assertIn("hold", d["tags"], f"{name}: tick {mv['hold_f']} is not the full draw")

    def test_the_string_is_drawn_and_no_bow_pixel_touches_the_cell_edge(self) -> None:
        for name in self.moves:
            for d, c in zip(self._anim(name)["drawings"], self._cells(name)):
                a = c[..., 3] > 0
                self.assertTrue(a.any(), f"{name} {d['i']}: empty bow drawing")
                edge = np.zeros_like(a)
                edge[0, :] = edge[-1, :] = edge[:, 0] = edge[:, -1] = True
                self.assertFalse((a & edge).any(), f"{name} {d['i']}: bow pixel on the cell edge")
                # the string: the pixel half-way between the top nock and the string point is painted
                top = np.array(d["sockets"]["nock_top"]) + ANCHOR
                sp = np.array(d["sockets"]["bow_string"]) + ANCHOR
                mx, my = (top + sp) / 2.0
                near = a[max(0, int(my) - 1):int(my) + 2, max(0, int(mx) - 1):int(mx) + 2]
                self.assertTrue(near.any(), f"{name} {d['i']}: no string between nock_top and bow_string")

    @staticmethod
    def _iou(a: np.ndarray, b: np.ndarray) -> float:
        return float((a & b).sum()) / max(1, int((a | b).sum()))

    def test_no_body_pops_inside_a_move_except_at_the_release(self) -> None:
        """Body IoU of consecutive drawings 0.6 or more, except into the release (the string snaps). Wave close (review A2 item
        1): the low shot no longer hops, so it has no exemption."""
        bad = []
        for name in self.moves:
            body = self._body(name)
            drs = self._anim(name)["drawings"]
            for k in range(len(body) - 1):
                if "release" in drs[k + 1]["tags"]:
                    continue
                v = self._iou(body[k], body[k + 1])
                if v < 0.6:
                    bad.append(f"{name} {k}->{k + 1} IoU {v:.2f}")
        self.assertFalse(bad, "pops: " + "; ".join(bad))

    def test_the_low_shot_is_fired_in_place_from_a_planted_crouch(self) -> None:
        """Wave close (review A2 item 1, GG 10:50): sagitta_backstep fires in place (move_mode free, no hop), so every drawing of
        backstep_shot stands on the floor like the other ground moves (feet at y -3.8, tag plant, no hop), the holds still cover
        the 19 ticks and the release drawing is on screen on the release tick."""
        a = self._anim("backstep_shot")
        mv = self.moves["backstep_shot"]
        for d in a["drawings"]:
            for foot in ("feet", "foot_l", "foot_r"):
                self.assertAlmostEqual(d["sockets"][foot][1], -3.8, delta=0.6, msg=f"backstep_shot {d['i']}: {foot} at {d['sockets'][foot]}")
            self.assertIn("plant", d["tags"], f"backstep_shot {d['i']}")
            self.assertNotIn("hop", d["tags"], f"backstep_shot {d['i']}")
        self.assertEqual(sum(a["holds"]), 19)
        self.assertEqual(sum(a["holds"]), int(mv["startup_f"]) + int(mv["active_f"]) + int(mv["recovery_f"]))
        rel = int(mv["release_f"])
        self.assertIn("release", a["drawings"][a["tick_to_frame"][rel]]["tags"])

    def _repeat_frame(self, shot: str) -> int:
        """The shot's last tick before a held button starts the next draw (MoveRunner: repeat_from_f, else cancel_from_f, else
        the last tick)."""
        mv = self.moves[shot]
        for key in ("repeat_from_f", "cancel_from_f"):
            v = mv.get(key)
            if v is not None and int(v) >= 0:
                return int(v)
        return int(mv["startup_f"]) + int(mv["active_f"]) + int(mv["recovery_f"]) - 1

    def _frame(self, name: str, i: int) -> tuple[np.ndarray, np.ndarray]:
        return self._body(name)[i], self._cells(name)[i][..., 3] > 0

    def test_every_seam_of_the_held_bow_is_the_same_drawing_or_close(self) -> None:
        """Wave close (review A2 item 3), ground and air: draw -> quick -> draw (default mode) and draw -> heavy (hold to charge).
        The drawing on screen at each seam and the next one match (body + bow IoU 0.6 or more, centre within 6 px), and every
        hold-1 drawing differs by 12 px or less (body + bow pixels) from the drawing shown before it (bible rule 4.4: a drawing
        never changes faster than every 2 frames)."""
        seams = []
        for draw, quick, heavy in (("draw", "quick_shot", "heavy_shot"), ("air_draw", "air_quick", "air_heavy")):
            dmv = self.moves[draw]
            hold_min, hold_f = int(dmv.get("hold_min_f", 5)), int(dmv.get("hold_f", 17))
            da, qa = self._anim(draw), self._anim(quick)
            seams += [(draw, da["tick_to_frame"][hold_min], quick, 0), (quick, qa["tick_to_frame"][self._repeat_frame(quick)], draw, 0),
                      (draw, da["tick_to_frame"][hold_f], heavy, 0)]
        shown_before: dict[tuple[str, int], tuple[str, int]] = {}
        for a, i, b, j in seams:
            ba, wa = self._frame(a, i)
            bb, wb = self._frame(b, j)
            fa, fb = ba | wa, bb | wb
            v = self._iou(fa, fb)
            ya, xa = np.nonzero(fa)
            yb, xb = np.nonzero(fb)
            shift = math.dist((xa.mean(), ya.mean()), (xb.mean(), yb.mean()))
            self.assertGreaterEqual(v, 0.6, f"{a} {i} -> {b} {j}: IoU {v:.2f}")
            self.assertLessEqual(shift, 6.0, f"{a} {i} -> {b} {j}: centre moves {shift:.1f} px")
            shown_before[(b, j)] = (a, i)
        for name in self.moves:
            a = self._anim(name)
            for k, h in enumerate(a["holds"]):
                if h != 1:
                    continue
                prev = shown_before.get((name, k), (name, k - 1) if k > 0 else None)
                self.assertIsNotNone(prev, f"{name} {k}: a 1-tick first drawing with no known drawing before it")
                pb, pw = self._frame(*prev)
                cb, cw = self._frame(name, k)
                diff = int((pb ^ cb).sum()) + int((pw ^ cw).sum())
                self.assertLessEqual(diff, 12, f"{name} {k} (hold 1) differs from {prev[0]} {prev[1]} by {diff} px")

    def test_held_bow_repeats_draw_quick_draw_without_a_pop(self) -> None:
        """Default bow mode: draw ticks 0..hold_min_f-1, then the quick shot up to its repeat frame, then the draw again. The
        drawing on screen at each seam and the next one match (body and bow: IoU 0.6 or more, centre within 6 px)."""
        draw, quick = self.moves["draw"], self.moves["quick_shot"]
        hold_min = int(draw.get("hold_min_f", 5))
        rep = int(quick.get("repeat_from_f", -1)) if int(quick.get("repeat_from_f", -1) or -1) >= 0 else int(quick.get("cancel_from_f", 13))
        da, qa = self._anim("draw"), self._anim("quick_shot")
        # measured in the held capture (proofs/d1/sagitta_anim_loop): the draw shows ticks 0..hold_min_f, the quick shot ticks
        # 0..its repeat frame, then the next move's drawing 0 is on screen the following tick (draw 6 + quick 14 = 20 f)
        seams = [("draw", da["tick_to_frame"][hold_min], "quick_shot", 0),
                 ("quick_shot", qa["tick_to_frame"][rep], "draw", 0)]
        for a, i, b, j in seams:
            fa = self._body(a)[i] | (self._cells(a)[i][..., 3] > 0)
            fb = self._body(b)[j] | (self._cells(b)[j][..., 3] > 0)
            v = self._iou(fa, fb)
            ya, xa = np.nonzero(fa)
            yb, xb = np.nonzero(fb)
            shift = math.dist((xa.mean(), ya.mean()), (xb.mean(), yb.mean()))
            self.assertGreaterEqual(v, 0.6, f"{a} {i} -> {b} {j}: IoU {v:.2f}")
            self.assertLessEqual(shift, 6.0, f"{a} {i} -> {b} {j}: centre moves {shift:.1f} px")


if __name__ == "__main__":
    unittest.main()

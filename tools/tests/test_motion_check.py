"""Unit tests for tools/motion_check.py with SYNTHETIC strips: one clean move that passes, and one
broken move per check that must turn that check RED (a pop, a sliding foot, a tip that does not
sweep, a hand off the grip, a misaligned effect, a lingering hitbox, a 3-4-3-4 judder)."""
from __future__ import annotations

import json
import math
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import motion_check as mc  # noqa: E402

CELL = (64, 64)
ANCHOR = (32, 56)
PAL = [tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) for h in
       (m["hex"] for m in json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))["master"][3:6])]


def body_cell(shift: int = 0) -> np.ndarray:
    """A 9x24 two-colour body standing on the anchor row (the pattern keeps pixel_lint's scale check at 1)."""
    img = np.zeros((CELL[1], CELL[0], 4), np.uint8)
    x0, y0 = 28 + shift, ANCHOR[1] - 24
    for y in range(24):
        for x in range(9):
            c = PAL[0] if (x * 3 + y * 5) % 7 < 4 else PAL[1]
            img[y0 + y, x0 + x] = (*c, 255)
    return img


def tip_at(deg: float, r: float = 28.0, chest: tuple[float, float] = (0.0, -30.0)) -> tuple[float, float]:
    a = math.radians(deg)
    return (chest[0] + r * math.cos(a), chest[1] + r * math.sin(a))


def slash_drawings(angles: list[float], tags: list[list[str]], grip_gap: float = 0.0, shifts: list[int] | None = None) -> list[dict]:
    out = []
    for i, (a, tg) in enumerate(zip(angles, tags)):
        hand = tip_at(a, 12.0)
        tip = tip_at(a, 28.0)
        out.append({
            "i": i, "hold": 1, "tags": tg, "weapon_front": True, "shift": (shifts or [0] * len(angles))[i],
            "sockets": {"chest": [0.0, -30.0], "hand_r": list(hand), "hand_l": [2.0, -26.0],
                        "weapon_base": [hand[0] + grip_gap, hand[1]], "weapon_tip": list(tip),
                        "foot_l": [5.0, 0.0], "foot_r": [-5.0, 0.0], "feet": [0.0, 0.0]}})
    return out


class Scene:
    """Writes a schema-1 sprite JSON + strips + one AttackData .tres + a synthetic fx catalog in a temp dir."""

    def __init__(self, tmp: Path):
        self.tmp = tmp
        self.anims: dict = {}
        self.attacks: list[str] = []
        self.catalog: dict = {}

    def add_anim(self, name: str, drawings: list[dict], t2f: list[int], attack_id: str = "", loop: bool = False,
                 phases: dict | None = None) -> None:
        n = len(drawings)
        strip = np.zeros((CELL[1], CELL[0] * n, 4), np.uint8)
        for k, d in enumerate(drawings):
            strip[:, k * CELL[0]:(k + 1) * CELL[0]] = body_cell(int(d.get("shift", 0)))
        Image.fromarray(strip, "RGBA").save(self.tmp / f"{name}.png")
        a = {"strip": f"{name}.png", "cell": list(CELL), "anchor": list(ANCHOR), "frames": n, "loop": loop,
             "ticks": len(t2f), "tick_to_frame": t2f,
             "drawings": [{k: v for k, v in d.items() if k != "shift"} for d in drawings]}
        if attack_id:
            a["attack_id"] = attack_id
        if phases:
            a["phases"] = phases
        self.anims[name] = a

    def add_attack(self, name: str, **kw) -> None:
        f = {"id": f'&"{name}"', "type": '&"ferrum"', "sprite_anim": f'&"{kw.pop("sprite_anim", name)}"'}
        for k, v in kw.items():
            if isinstance(v, str):
                f[k] = f'&"{v}"'
            elif isinstance(v, bool):
                f[k] = "true" if v else "false"
            elif isinstance(v, (list, tuple)) and v and isinstance(v[0], (list, tuple)):
                f[k] = "Array[Rect2]([" + ", ".join("Rect2(" + ", ".join(str(x) for x in r) + ")" for r in v) + "])"
            elif isinstance(v, (list, tuple)):
                f[k] = "PackedInt32Array(" + ", ".join(str(x) for x in v) + ")"
            else:
                f[k] = str(v)
        body = "\n".join(f"{k} = {v}" for k, v in f.items())
        (self.tmp / "atk").mkdir(exist_ok=True)
        (self.tmp / "atk" / f"{name}.tres").write_text(f"[gd_resource type=\"Resource\" format=3]\n\n[resource]\n{body}\n", encoding="utf-8")

    def add_fx(self, fid: str = "test_arc", angles: tuple = (0, 90), size: int = 96, kind: str = "arc") -> None:
        pivot = size // 2
        sheet = np.zeros((size * len(angles), size * 2, 4), np.uint8)
        for r in range(len(angles)):
            for c in range(2):
                for y in range(size):
                    for x in range(size):
                        col = PAL[(x + y) % 2] if (x * 7 + y * 3) % 5 else PAL[2]
                        sheet[r * size + y, c * size + x] = (*col, 255)
        Image.fromarray(sheet, "RGBA").save(self.tmp / f"{fid}.png")
        self.catalog[fid] = {"kind": kind, "size": [size, size], "pivot": [pivot, pivot], "fps": 30, "angles": list(angles),
                             "sheet": str(self.tmp / f"{fid}.png"), "act": None}

    def run(self, speeds: dict | None = None, **kw):
        (self.tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": self.anims}), encoding="utf-8")
        (self.tmp / "catalog.json").write_text(json.dumps(self.catalog), encoding="utf-8")
        moves, ctx = mc.run(self.tmp / "sprite.json", self.tmp / "atk" if self.attacks is not None else None,
                            catalog=self.tmp / "catalog.json", speeds=speeds, **kw)
        return {m.name: m for m in moves}, ctx


# tick layout of the synthetic slash: startup 4, active 2, recovery 6 (total 12)
T2F = [0, 0, 1, 1, 2, 3, 4, 4, 4, 5, 5, 5]
TAGS = [[], [], ["strike"], ["strike", "contact"], [], []]
ANGLES = [-20, -120, -30, 40, 50, 20]  # guard, wind-up (tip goes BACK = counter-clockwise), strike, contact, follow-through
RECTS = [(-4, -100, 104, 104), (-4, -100, 104, 104)]
ATK = dict(startup_f=4, active_f=2, recovery_f=6, swing_kind="slash", swing_dir=1, sprite_anim="slash",
           fx_id="test_arc", fx_socket="weapon_tip", fx_angle_deg=0.0, fx_spawn_f=4, fx_hit_f=[0], hit_rects=RECTS)


def make_slash(tmp: Path, angles=None, tags=None, grip_gap=0.0, shifts=None, atk=None, t2f=None, fx_angle=None) -> tuple[dict, object]:
    sc = Scene(tmp)
    sc.add_fx()
    sc.add_anim("slash", slash_drawings(angles or ANGLES, tags or TAGS, grip_gap, shifts), t2f or T2F, attack_id="test.slash",
                phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
    a = dict(ATK)
    a.update(atk or {})
    if fx_angle is not None:
        a["fx_angle_deg"] = fx_angle
    sc.add_attack("slash", **{k: v for k, v in a.items() if k != "sprite_anim"})
    return sc.run()


def run_cycle(tmp: Path, foot_x_per_drawing: float, speed: float) -> dict:
    """4 drawings x 2 ticks. foot_r is planted on drawings 0-1, foot_l on 2-3; planted x steps by foot_x_per_drawing."""
    sc = Scene(tmp)
    draws = []
    for i in range(4):
        right = i < 2
        k = i % 2
        x = 8.0 + foot_x_per_drawing * k
        draws.append({"i": i, "hold": 2, "tags": [], "weapon_front": True, "sockets": {
            "foot_r": [x if right else 0.0, 0.0 if right else -8.0], "foot_l": [0.0 if right else x, -8.0 if right else 0.0],
            "hand_r": [4.0, -30.0], "chest": [0.0, -30.0]}})
    sc.add_anim("run", draws, [0, 0, 1, 1, 2, 2, 3, 3], loop=True)
    sc.attacks = []
    sc.catalog = {}
    return sc.run(speeds={"_run": speed})[0]


class MotionCheckTest(unittest.TestCase):
    def tmp(self) -> Path:
        d = tempfile.TemporaryDirectory()
        self.addCleanup(d.cleanup)
        return Path(d.name)

    def assertAllGreen(self, mv, skip: tuple = ("latency",)) -> None:
        for name, r in mv.results.items():
            if name in skip:
                continue
            self.assertEqual(r.status, mc.GREEN, f"{mv.name}.{name} should be GREEN but is {r.status}: {r.msg} {r.detail}")

    # ---- the clean move ----------------------------------------------------

    def test_clean_slash_is_green(self) -> None:
        moves, _ = make_slash(self.tmp())
        mv = moves["slash"]
        for c in ("pops", "swing", "grip", "fx", "hitbox", "timing", "pixels"):
            self.assertEqual(mv.results[c].status, mc.GREEN, f"{c}: {mv.results[c].msg} {mv.results[c].detail}")
        # a strip with no mirror measurement is never green: the sockets-in-cell proxy can only prove a mirror wrong
        self.assertEqual(mv.results["mirror"].status, mc.GREY, mv.results["mirror"].msg)
        self.assertIn("no mirror measurement", mv.results["mirror"].msg)
        self.assertEqual(mv.results["latency"].status, mc.GREY)  # no logs: grey, never green
        self.assertEqual(mv.results["judder"].status, mc.NA)

    def test_clean_run_is_green(self) -> None:
        moves = run_cycle(self.tmp(), foot_x_per_drawing=-8.0, speed=240.0)
        mv = moves["run"]
        for c in ("pops", "foot", "judder", "pixels"):
            self.assertEqual(mv.results[c].status, mc.GREEN, f"{c}: {mv.results[c].msg} {mv.results[c].detail}")
        self.assertEqual(mv.results["mirror"].status, mc.GREY, mv.results["mirror"].msg)  # nothing to measure it with

    # ---- one broken move per check -----------------------------------------

    def test_pop_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), shifts=[0, 0, 0, 0, 20, 0], tags=[[], [], ["strike"], ["strike"], [], []])
        r = moves["slash"].results["pops"]
        self.assertEqual(r.status, mc.RED, r.msg)

    def test_strike_drawings_are_exempt_from_pops(self) -> None:
        moves, _ = make_slash(self.tmp(), shifts=[0, 0, 24, 24, 0, 0])
        self.assertEqual(moves["slash"].results["pops"].status, mc.RED)  # 1 -> 2 is strike (exempt) but 3 -> 4 pops back
        moves, _ = make_slash(self.tmp(), shifts=[0, 0, 24, 0, 0, 0], tags=[[], [], ["smear"], ["strike", "contact"], [], []])
        self.assertEqual(moves["slash"].results["pops"].status, mc.GREEN)

    def test_sliding_foot_is_red(self) -> None:
        moves = run_cycle(self.tmp(), foot_x_per_drawing=0.0, speed=240.0)  # foot stays put in the sprite while the hero runs
        r = moves["run"].results["foot"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertGreater(float(r.msg.split("drift ")[1].split(" px")[0]), 1.0)

    def test_foot_slide_needs_the_right_stride(self) -> None:
        moves = run_cycle(self.tmp(), foot_x_per_drawing=-8.0, speed=300.0)  # stride for 240, but the hero runs at 300
        self.assertEqual(moves["run"].results["foot"].status, mc.RED)

    def test_tip_that_does_not_sweep_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), angles=[-20, -120, -100, -70, 50, 20])  # only 50 degrees across the strike
        r = moves["slash"].results["swing"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("sweep", r.msg)

    def test_swing_in_the_wrong_direction_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"swing_dir": -1})
        self.assertEqual(moves["slash"].results["swing"].status, mc.RED)

    def test_no_windup_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), angles=[-20, -10, 10, 90, 50, 20])  # the tip never goes back before the strike
        r = moves["slash"].results["swing"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("wind-up", r.msg)

    def test_hand_off_the_grip_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), grip_gap=5.0)
        r = moves["slash"].results["grip"]
        self.assertEqual(r.status, mc.RED, r.msg)

    def test_misaligned_effect_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), fx_angle=90.0)
        r = moves["slash"].results["fx"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("deg", r.msg)

    def test_effect_that_misses_the_tip_path_is_red(self) -> None:
        sc = Scene(self.tmp())
        sc.add_fx(size=24)  # a small effect cannot cover a 160 degree sweep
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"})
        moves, _ = sc.run()
        r = moves["slash"].results["fx"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("covers", r.msg)

    def test_lingering_hitbox_is_red(self) -> None:
        # the hitbox stays live for 5 frames: it is still on while the blade is already in the recovery drawings
        moves, _ = make_slash(self.tmp(), atk={"active_f": 5, "recovery_f": 3, "hit_rects": [RECTS[0]] * 5})
        r = moves["slash"].results["hitbox"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("not striking", r.msg)

    def test_hitbox_behind_the_hero_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"hit_rects": [(-40, -100, 100, 104)] * 2})
        self.assertEqual(moves["slash"].results["hitbox"].status, mc.RED)

    def test_a_radial_burst_may_reach_behind_the_hero(self) -> None:
        # a burst around the caster pushes away from him (AttackData.radial): reaching behind is its job, not a fault
        moves, _ = make_slash(self.tmp(), atk={"hit_rects": [(-40, -100, 100, 104)] * 2, "radial": True})
        self.assertNotIn("behind", moves["slash"].results["hitbox"].msg)

    def test_hitbox_that_misses_the_effect_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"hit_rects": [(0, -20, 10, 10)] * 2})
        r = moves["slash"].results["hitbox"]
        self.assertEqual(r.status, mc.RED, r.msg)

    def test_timing_strike_off_the_first_active_frame_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"startup_f": 5, "active_f": 2, "recovery_f": 5})
        r = moves["slash"].results["timing"]
        self.assertEqual(r.status, mc.RED, r.msg)

    def test_timing_strip_length_is_red(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"recovery_f": 9})
        self.assertEqual(moves["slash"].results["timing"].status, mc.RED)

    def test_judder_3_4_3_4_is_red(self) -> None:
        moves = run_cycle(self.tmp(), foot_x_per_drawing=-8.0, speed=208.0)  # 3.47 px/f steps 3,4,3,4
        r = moves["run"].results["judder"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertEqual(mc.snapped_steps(240.0 / 60.0)[2:6], [4, 4, 4, 4])
        self.assertEqual(sorted(set(mc.snapped_steps(208.0 / 60.0)[2:])), [3, 4])

    def test_judder_from_a_bridge_log(self) -> None:
        tmp = self.tmp()
        rows = [{"f": f, "Hero": {"x": 100 + 3.5 * f, "vx": 210.0, "vy": 0.0, "floor": True, "state": "run", "facing": 1}} for f in range(30)]
        (tmp / "log.json").write_text(json.dumps({"tape": "x", "rows": rows}), encoding="utf-8")
        sc = Scene(tmp)
        draws = [{"i": i, "hold": 2, "tags": [], "weapon_front": True, "sockets": {"foot_r": [8.0 - 8 * (i % 2), 0.0], "foot_l": [0.0, -8.0]}} for i in range(2)]
        sc.add_anim("run", draws, [0, 0, 1, 1], loop=True)
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        moves, _ = mc.run(tmp / "sprite.json", None, bridge=[tmp / "log.json"], speeds={"_run": 240.0}, catalog=tmp / "none.json")
        r = {m.name: m for m in moves}["run"].results["judder"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("x", r.msg)

    def _run_log_verdict(self, rows: list[dict]) -> str:
        tmp = self.tmp()
        (tmp / "log.json").write_text(json.dumps({"tape": "x", "rows": rows}), encoding="utf-8")
        sc = Scene(tmp)
        draws = [{"i": i, "hold": 2, "tags": [], "weapon_front": True, "sockets": {"foot_r": [8.0 - 8 * (i % 2), 0.0], "foot_l": [0.0, -8.0]}} for i in range(2)]
        sc.add_anim("run", draws, [0, 0, 1, 1], loop=True)
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        moves, _ = mc.run(tmp / "sprite.json", None, bridge=[tmp / "log.json"], speeds={"_run": 240.0}, catalog=tmp / "none.json")
        return {m.name: m for m in moves}["run"].results["judder"].status

    def test_judder_snaps_like_godot_not_like_banker_rounding(self) -> None:
        # 3 px/f from a half pixel: Godot's floor(x + 0.5) steps 3,3,3; Python's round() (half to even) steps 4,2,4 and read RED
        rows = [{"f": f, "Hero": {"x": 100.5 + 3.0 * f, "vx": 180.0, "vy": 0.0, "floor": True, "state": "run", "facing": 1}} for f in range(30)]
        self.assertEqual(self._run_log_verdict(rows), mc.GREEN)

    def test_judder_does_not_read_a_window_that_contains_a_dash_step(self) -> None:
        # run 4 px/f, a dash in between (its rows are not the run's: dropped), run 4 px/f again 56 px further on (builder 1: tour steps 4,4,56,4)
        rows, x = [], 100.0
        for f in range(40):
            dash = 12 <= f < 16
            x += 14.0 if dash else 4.0
            rows.append({"f": f, "Hero": {"x": x, "vx": 840.0 if dash else 240.0, "vy": 0.0, "floor": True, "state": "dash" if dash else "run", "facing": 1}})
        self.assertEqual(self._run_log_verdict(rows), mc.GREEN)
        # a real 3,4,3,4 stutter inside one run window is still RED
        rows = [{"f": f, "Hero": {"x": 100.0 + 3.5 * f, "vx": 210.0, "vy": 0.0, "floor": True, "state": "run", "facing": 1}} for f in range(30)]
        self.assertEqual(self._run_log_verdict(rows), mc.RED)

    def test_latency_from_bridge_logs(self) -> None:
        tmp = self.tmp()
        (tmp / "tapes").mkdir()
        (tmp / "tapes" / "hop.json").write_text(json.dumps({"name": "hop", "holds": {"jump": [[10, 12]]}}), encoding="utf-8")

        def log(lat: int) -> Path:
            rows = []
            for f in range(30):
                up = f >= 10 + lat
                rows.append({"f": f, "Hero": {"x": 0, "vx": 0, "vy": -300.0 if up else 0.0, "floor": not up, "state": "air" if up else "idle", "facing": 1}})
            p = tmp / f"log{lat}.json"
            p.write_text(json.dumps({"tape": "hop", "rows": rows}), encoding="utf-8")
            return p

        sc = Scene(tmp)
        sc.add_anim("rise", [{"i": 0, "hold": 2, "tags": [], "weapon_front": True, "sockets": {}}], [0, 0])
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        for lat, want in ((1, mc.GREEN), (4, mc.RED)):
            moves, ctx = mc.run(tmp / "sprite.json", None, bridge=[log(lat)], catalog=tmp / "none.json")
            ctx.tapes_dir = tmp / "tapes"
            mv = {m.name: m for m in moves}["rise"]
            mv.results["latency"] = mc.check_latency(mv, ctx)
            self.assertEqual(mv.results["latency"].status, want, mv.results["latency"].msg)

    def test_mirror_socket_outside_the_cell_is_red(self) -> None:
        d = slash_drawings(ANGLES, TAGS)
        d[3]["sockets"]["weapon_tip"] = [80.0, -30.0]
        sc = Scene(self.tmp())
        sc.add_fx()
        sc.add_anim("slash", d, T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"})
        moves, _ = sc.run()
        self.assertEqual(moves["slash"].results["mirror"].status, mc.RED)

    def test_pixel_lint_failure_is_red(self) -> None:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_anim("idle", [{"i": 0, "hold": 2, "tags": [], "weapon_front": True, "sockets": {"foot_l": [5.0, 0.0], "foot_r": [-5.0, 0.0]}}], [0, 0])
        png = tmp / "idle.png"
        img = np.asarray(Image.open(png).convert("RGBA")).copy()
        img[40, 30] = (10, 200, 30, 128)  # soft alpha and an off-palette colour
        Image.fromarray(img, "RGBA").save(png)
        sc.attacks, sc.catalog = [], {}
        moves, _ = sc.run()
        self.assertEqual(moves["idle"].results["pixels"].status, mc.RED)

    # ---- review round 1: the checks that had no failing test, scoped log checks, the fx origin ----------------

    def _scene_with(self, drawings, atk, t2f=None, fx_act: bool = False, fx_kind: str = "arc", extra_phases=None):
        sc = Scene(self.tmp())
        sc.add_fx(kind=fx_kind)
        if fx_act:
            sc.catalog["test_arc"]["act"] = {"windup": 0.55, "hits": [0.06], "freeze": 0.14, "recovery": 0.11}
        sc.add_anim("slash", drawings, t2f or T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in atk.items() if k != "sprite_anim"})
        moves, ctx = sc.run()
        return moves["slash"], ctx

    def test_fx_origin_is_the_offset_not_a_hard_coded_zero(self) -> None:
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_offset=[10, 0]))
        r = mv.results["fx"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("fx_offset_note", r.msg)
        # 2 px is on the socket; a written reason accepts up to 16 px and says so; beyond 16 px nothing helps
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_offset=[2, 0]))
        self.assertEqual(mv.results["fx"].status, mc.GREEN, mv.results["fx"].msg)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_offset=[0, 10], fx_offset_note="pivot is at the feet"))
        self.assertNotEqual(mv.results["fx"].status, mc.RED, mv.results["fx"].msg)
        self.assertIn("accepted deviation", " ".join(mv.results["fx"].detail) + mv.results["fx"].msg)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_offset=[20, 0], fx_offset_note="far"))
        self.assertEqual(mv.results["fx"].status, mc.RED, mv.results["fx"].msg)

    def _thrust(self, tips: list[float]) -> list[dict]:
        out = []
        for i, x in enumerate(tips):
            out.append({"i": i, "hold": 1, "tags": TAGS[i], "weapon_front": True,
                        "sockets": {"chest": [0.0, -30.0], "hand_r": [x - 16.0, -30.0], "hand_l": [2.0, -26.0],
                                    "weapon_base": [x - 16.0, -30.0], "weapon_tip": [x, -30.0],
                                    "foot_l": [5.0, 0.0], "foot_r": [-5.0, 0.0], "feet": [0.0, 0.0]}})
        return out

    def test_thrust_that_does_not_travel_is_red(self) -> None:
        atk = dict(ATK, swing_kind="thrust", fx_angle_deg=0.0)
        mv, _ = self._scene_with(self._thrust([14, 4, 22, 34, 30, 20]), atk)
        self.assertEqual(mv.results["swing"].status, mc.GREEN, mv.results["swing"].msg)
        mv, _ = self._scene_with(self._thrust([14, 4, 8, 11, 10, 8]), atk)  # the tip moves 7 px forward: a poke, not a thrust
        r = mv.results["swing"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("thrust travel", r.msg)
        mv, _ = self._scene_with(self._thrust([14, 4, 22, 34, 30, 20]), dict(atk, fx_angle_deg=90.0))  # thrusting the wrong way
        self.assertEqual(mv.results["swing"].status, mc.RED)

    def test_second_dagger_hand_off_its_grip_is_red(self) -> None:
        def daggers(gap_l: float) -> list[dict]:
            d = slash_drawings(ANGLES, TAGS)
            for x in d:
                hl = x["sockets"]["hand_l"]
                x["sockets"]["weapon_base_l"] = [hl[0] + gap_l, hl[1]]
            return d
        mv, _ = self._scene_with(daggers(0.0), dict(ATK, grip_mode="daggers"))
        self.assertEqual(mv.results["grip"].status, mc.GREEN, mv.results["grip"].msg)
        mv, _ = self._scene_with(daggers(6.0), dict(ATK, grip_mode="daggers"))
        r = mv.results["grip"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertTrue(any("hand_l" in line for line in r.detail), r.detail)

    def test_bow_hand_off_the_string_while_drawing_is_red(self) -> None:
        def bow(string_gap: float, grip_gap: float = 0.0) -> list[dict]:
            d = slash_drawings(ANGLES, [["draw"]] * 6)
            for x in d:
                hr, hl = x["sockets"]["hand_r"], x["sockets"]["hand_l"]
                x["sockets"]["bow_grip"] = [hl[0] + grip_gap, hl[1]]
                x["sockets"]["bow_string"] = [hr[0] + string_gap, hr[1]]
            return d
        atk = dict(ATK, grip_mode="bow", swing_kind="shoot")
        mv, _ = self._scene_with(bow(0.0), atk)
        self.assertEqual(mv.results["grip"].status, mc.GREEN, mv.results["grip"].msg)
        mv, _ = self._scene_with(bow(7.0), atk)
        r = mv.results["grip"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertTrue(any("hand_r" in line for line in r.detail), r.detail)
        mv, _ = self._scene_with(bow(0.0, 6.0), atk)  # the bow hand off the grip
        self.assertEqual(mv.results["grip"].status, mc.RED)

    def test_projectile_must_leave_the_release_drawing_from_the_hand_or_string(self) -> None:
        def shooter(release_tag_on: int, string_gap: float) -> list[dict]:
            d = slash_drawings(ANGLES, [["release"] if i == release_tag_on else [] for i in range(6)])
            for x in d:
                hr = x["sockets"]["hand_r"]
                x["sockets"]["bow_string"] = [hr[0] + string_gap, hr[1]]
            return d
        atk = dict(ATK, swing_kind="shoot", grip_mode="none", fx_id="test_arc", fx_socket="bow_string", release_f=4, fx_spawn_f=4)
        # release_f 4 -> tick_to_frame[4] = drawing 2
        mv, _ = self._scene_with(shooter(2, 0.0), atk, fx_kind="projectile")
        self.assertEqual(mv.results["fx"].status, mc.GREEN, mv.results["fx"].msg)
        mv, _ = self._scene_with(shooter(3, 0.0), atk, fx_kind="projectile")  # the release drawing is 3, the arrow leaves on 2
        r = mv.results["fx"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("release drawing", r.msg)
        mv, _ = self._scene_with(shooter(2, 9.0), atk, fx_kind="projectile")  # leaves 9 px from the hand
        r = mv.results["fx"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("nearest hand/bow socket", r.msg)

    def test_fx_act_timing_mismatch_is_red(self) -> None:
        good = dict(ATK, fx_spawn_f=0, fx_hit_f=[4], fx_windup_f=33, fx_freeze_f=8, fx_recovery_f=7)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), good, fx_act=True)
        self.assertEqual(mv.results["timing"].status, mc.GREEN, mv.results["timing"].msg)
        for key, val in (("fx_windup_f", 50), ("fx_freeze_f", 2), ("fx_recovery_f", 20)):
            mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(good, **{key: val}), fx_act=True)
            r = mv.results["timing"]
            self.assertEqual(r.status, mc.RED, f"{key}: {r.msg}")
            self.assertIn(key, r.msg)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(good, fx_spawn_f=3), fx_act=True)  # contact lands on frame 7, not 4
        self.assertEqual(mv.results["timing"].status, mc.RED)

    def test_mirror_checks_the_fx_variant_and_the_hit_rect(self) -> None:
        from unittest import mock
        real = mc.pick_variant

        def not_mirrored(entry, facing, angle_deg):  # a spawner that forgets to mirror the facing-left variant
            return real(entry, 1, angle_deg)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_angle_deg=45.0))
        self.assertEqual(mv.results["mirror"].status, mc.GREY, mv.results["mirror"].msg)  # the proxy finds nothing wrong, but proves nothing
        with mock.patch.object(mc, "pick_variant", not_mirrored):
            mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, fx_angle_deg=45.0))
        r = mv.results["mirror"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertTrue(any("facing left points" in line for line in r.detail), r.detail)
        mv, _ = self._scene_with(slash_drawings(ANGLES, TAGS), dict(ATK, hit_rects=[(-40, -100, 100, 104)] * 2))
        r = mv.results["mirror"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertTrue(any("mirrored rect straddles" in line for line in r.detail), r.detail)

    # ---- log checks: scoped per move, never fooled by hit-stop, drawing-based ------------------------------

    def _logs(self, tmp: Path, holds: dict, rows: list[dict], name: str = "t") -> Path:
        (tmp / "tapes").mkdir(exist_ok=True)
        (tmp / "tapes" / f"{name}.json").write_text(json.dumps({"name": name, "holds": holds}), encoding="utf-8")
        p = tmp / f"{name}_log.json"
        p.write_text(json.dumps({"tape": name, "rows": rows}), encoding="utf-8")
        return p

    @staticmethod
    def _row(f: int, state: str = "idle", atk: str = "", cf: int = -1, hitstop: int = 0, x: float = 0.0, vx: float = 0.0,
             facing: int = 1, vy: float = 0.0, anim: str | None = None, dr: int = 0, floor: bool = True,
             cdr: str | None = "auto") -> dict:
        r: dict = {"f": f, "Hero": {"x": x, "vx": vx, "vy": vy, "floor": floor, "state": state, "facing": facing, "hitstop": hitstop},
                   "Combat": {"atk": atk, "cf": cf, "hb": False}}
        if cdr == "auto":  # MoveRunner.drawn_label(): "<anim>:<drawing>" while a move shows a drawing, "" otherwise
            r["Combat"]["dr"] = f"{atk}:{max(cf, 0)}" if atk else ""
        elif cdr is not None:
            r["Combat"]["dr"] = cdr
        if anim is not None:
            r["Visual"] = {"anim": anim, "frame": dr}
        return r

    def test_attack_latency_is_measured_per_move_including_chained_presses(self) -> None:
        tmp = self.tmp()

        def rows(second_start: int) -> list[dict]:
            out = []
            for f in range(0, 40):
                if 10 <= f < second_start:
                    out.append(self._row(f, "attack", "slash_1", f - 10))
                elif f >= second_start:
                    out.append(self._row(f, "attack", "slash_2", f - second_start))
                else:
                    out.append(self._row(f))
            return out
        # presses: f10 starts slash_1 at once; f15 is made inside slash_1 (cancel window opens at its frame 8 = f18)
        holds = {"attack": [[10, 11], [15, 16]]}
        ctx = mc.Ctx(catalog={}, tapes_dir=tmp / "tapes")
        ctx.attacks = {"slash_1": {"id": "slash_1", "next_id": "slash_2", "cancel_from_f": 8}, "slash_2": {"id": "slash_2", "next_id": ""}}
        for start2, want in ((19, 1), (23, 5)):
            ctx.cache.clear()
            lat = mc.measure_move_latency([json.loads(self._logs(tmp, holds, rows(start2)).read_text(encoding="utf-8"))], ctx)
            self.assertEqual(lat["slash_1"][0][0], 0, lat)
            self.assertEqual(lat["slash_2"][0][0], want, lat)  # the chained press counts (it used to be dropped)
        # hit-stop frames do not count: slash_2 starts 4 frames late but 3 of them were a freeze
        frozen = rows(22)
        for r in frozen:
            if 18 <= r["f"] < 21:
                r["Hero"]["hitstop"] = 2
        ctx.cache.clear()
        lat = mc.measure_move_latency([json.loads(self._logs(tmp, holds, frozen).read_text(encoding="utf-8"))], ctx)
        self.assertEqual(lat["slash_2"][0][0], 1, lat)

    def test_attack_latency_check_is_per_move_in_the_table(self) -> None:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_fx()
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"})
        sc.add_attack("other", **{k: v for k, v in ATK.items() if k != "sprite_anim"}, sprite_anim="slash")
        for lat, want in ((1, mc.GREEN), (4, mc.RED)):
            rows = [self._row(f, "attack", "slash", f - (10 + lat)) if 10 + lat <= f < 22 + lat else self._row(f) for f in range(40)]
            log = self._logs(tmp, {"attack": [[10, 11]]}, rows)
            (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
            (tmp / "catalog.json").write_text(json.dumps(sc.catalog), encoding="utf-8")
            moves, ctx = mc.run(tmp / "sprite.json", tmp / "atk", bridge=[log], catalog=tmp / "catalog.json")
            ctx.tapes_dir = tmp / "tapes"
            ctx.cache.clear()
            by_id = {str(m.attack["id"]): m for m in moves if m.attack is not None}
            self.assertEqual(mc.check_latency(by_id["slash"], ctx).status, want, mc.check_latency(by_id["slash"], ctx).msg)
            # the other move never started in the log: grey, not green (it used to print the first slash's latency)
            self.assertEqual(mc.check_latency(by_id["other"], ctx).status, mc.GREY)

    def test_dash_latency_needs_the_drawing_to_change(self) -> None:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_anim("dash", [{"i": 0, "hold": 2, "tags": [], "weapon_front": True, "sockets": {}}], [0, 0])
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        for state_lat, draw_lat, want in ((1, 1, mc.GREEN), (1, 4, mc.RED), (4, 4, mc.RED)):
            rows = []
            for f in range(30):
                st = "dash" if f >= 10 + state_lat else "idle"
                an = "dash" if f >= 10 + draw_lat else "idle"
                rows.append(self._row(f, st, anim=an))
            log = self._logs(tmp, {"dash": [[10, 11]]}, rows)
            moves, ctx = mc.run(tmp / "sprite.json", None, bridge=[log], catalog=tmp / "none.json")
            ctx.tapes_dir = tmp / "tapes"
            ctx.cache.clear()
            mv = {m.name: m for m in moves}["dash"]
            r = mc.check_latency(mv, ctx)
            self.assertEqual(r.status, want, f"state {state_lat} drawing {draw_lat}: {r.msg}")

    def test_turnaround_latency_from_a_log(self) -> None:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_anim("skid", [{"i": 0, "hold": 2, "tags": [], "weapon_front": True, "sockets": {}}], [0, 0])
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        for lat, want in ((1, mc.GREEN), (2, mc.GREEN), (5, mc.RED)):
            rows = [self._row(f, "run", x=f * 3.0, vx=180.0, facing=-1 if f >= 10 + lat else 1) for f in range(30)]
            log = self._logs(tmp, {"move_left": [[10, 25]]}, rows)
            moves, ctx = mc.run(tmp / "sprite.json", None, bridge=[log], catalog=tmp / "none.json")
            ctx.tapes_dir = tmp / "tapes"
            ctx.cache.clear()
            r = mc.check_latency({m.name: m for m in moves}["skid"], ctx)
            self.assertEqual(r.status, want, f"turn after {lat}: {r.msg}")

    def test_judder_ignores_hit_stop_freezes_and_other_moves(self) -> None:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_fx()
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"}, move_mode="lunge", move_speed_px_s=180.0, move_from_f=0, move_to_f=12)
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        (tmp / "catalog.json").write_text(json.dumps(sc.catalog), encoding="utf-8")

        def verdict(rows: list[dict]) -> str:
            log = self._logs(tmp, {}, rows)
            moves, _ = mc.run(tmp / "sprite.json", tmp / "atk", bridge=[log], catalog=tmp / "catalog.json")
            return {str(m.attack["id"]): m for m in moves if m.attack is not None}["slash"].results["judder"].status
        # 3 px/f for 4 frames, a 4-frame freeze (x holds, vx stays 180, Hero.hitstop > 0), 3 px/f for 8 more
        x, rows = 100.0, []
        for f in range(16):
            frozen = 4 <= f < 8
            rows.append(self._row(f, "attack", "slash", f, hitstop=3 if frozen else 0, x=x, vx=180.0))
            if not frozen:
                x += 3.0
        self.assertEqual(verdict(rows), mc.GREEN)
        # the same rows without the hit-stop field are a 3,3,3,3,0,0,0,0 stutter: that is what the old check printed RED for
        for r in rows:
            r["Hero"]["hitstop"] = 0
        self.assertEqual(verdict(rows), mc.RED)
        # a real 3-4-3-4 judder inside the move is still RED
        x, rows = 100.0, []
        for f in range(20):
            rows.append(self._row(f, "attack", "slash", f, x=x, vx=210.0))
            x += 3.5
        self.assertEqual(verdict(rows), mc.RED)
        # ... but the same stepping outside the move (atk empty) is not this move's problem
        for r in rows:
            r["Combat"]["atk"] = ""
        self.assertEqual(verdict(rows), mc.GREEN)

    def test_shipped_ferrum_hit_rects_cover_their_effects_on_every_active_frame_with_the_real_idle_sockets(self) -> None:
        """Measured now, without Ferrum strips: the hero_v2 idle chest/feet sockets stand in for the move's own, so the
        hitbox column cannot come back RED when the strips arrive because of the data. Since review round 2 the check
        is per active frame: the effect frame shown on that tick against that tick's rect, shifted by the hero's travel
        since the effect spawned (effects stay in the world, the rect moves with the hero) plus fx_lead_f."""
        anims = mc.load_sprite(ROOT / "assets" / "approved" / "hero" / "hero_v2.json")
        idle = anims["idle"]
        socks = {n: idle.sock(0, n) for n in ("chest", "feet")}
        if not all(socks.values()):
            self.skipTest("hero_v2 idle has no chest/feet sockets")
        cat = mc.load_catalog()
        tune = mc.read_tuning_speeds()
        ctx = mc.Ctx(catalog=cat, catalog_base=mc.ROOT, speeds_px_s={"_run": tune.get("run_speed_px_s", 240.0), "_dash": tune.get("dash_speed_px_s", 840.0)})
        checked, worst = 0, {}
        arc_layer: list[str] = []
        for p in sorted((ROOT / "data" / "attacks").glob("ferrum_*.tres")):
            m = mc.load_attack(p)
            if m.get("_arc_layer"):  # Run 05: its hit rects ARE the arc sheet's pixels (tests/r5_b1 + ArcRects); the baked-hero socket check does not apply
                arc_layer.append(str(m["id"]))
                continue
            entry = cat.get(str(m.get("fx_id", "")))
            if not entry or not m["hit_rects"] or entry.get("kind") not in ("arc", "charged"):
                continue
            frames = mc.fx_frames(entry, mc.ROOT)
            self.assertIsNotNone(frames, m["id"])
            prof = mc.attack_speed_profile(m, mc.attack_total(m), ctx)
            spawn_f = int(m["fx_spawn_f"])
            if spawn_f < 0:
                hh = list(m.get("fx_hit_f") or [])
                spawn_f = max(0, int(m["startup_f"]) - (int(hh[0]) if hh else 0))
            base = socks[str(m["fx_socket"])]
            off = m.get("fx_offset") or [0.0, 0.0]
            sp = (base[0] + off[0] + mc.fx_lead_px(m, prof, spawn_f), base[1] + off[1])
            per = [(k, c) for k, c in mc.fx_contact_coverage(m, entry, frames, sp, prof, spawn_f) if c is not None]
            self.assertTrue(per, m["id"])
            worst[m["id"]] = min(c for _, c in per)
            self.assertGreaterEqual(worst[m["id"]], mc.HIT_COVER, f"{m['id']}: worst active frame covers {worst[m['id']] * 100:.0f}% ({[(k, round(c * 100)) for k, c in per]})")
            bad, _ = mc.fx_offset_verdict(m)
            self.assertIsNone(bad, f"{m['id']}: {bad}")
            checked += 1
        # Day 02: the 3 ground slashes are aimed (kind arc_aimed): their hit rects come per aim from Morcant's drawn blade
        # (assets/approved/hero_rig/upper.json), not from these baked-hero sockets, so 4 Ferrum arc moves are left here
        self.assertGreaterEqual(checked + len(arc_layer), 3)  # Night 02 A4: the dash slash left the baked-hero list; Run 05: the arc-layer moves leave it too
        # Day 01: no Ferrum move travels by itself any more (move_mode free), so no effect needs a lead
        self.assertNotIn("ferrum_dash_slash", worst)  # Night 02 A4: drawn by the rig now (the fitted ferrum_arc_s1)
        self.assertTrue("ferrum_pogo" in worst or "ferrum_pogo" in arc_layer)  # (ferrum_slash_3 is aimed since Day 02: checked against the rig, not here)
        for p in sorted((ROOT / "data" / "attacks").glob("ferrum_*.tres")):
            m = mc.load_attack(p)
            self.assertEqual(int(m["fx_lead_f"]), 0, m["id"])
            self.assertEqual(max(mc.attack_speed_profile(m, mc.attack_total(m), ctx)), 0.0, m["id"])

    def test_run_start_is_not_judged_at_the_run_speed(self) -> None:
        ctx = mc.Ctx(catalog={}, speeds_px_s={"run": 240.0, "_run": 240.0})
        self.assertIsNone(mc.loco_speed("run_start", ctx))
        self.assertEqual(mc.loco_speed("run", ctx), 240.0)

    def test_judder_ignores_the_final_decel_step_and_an_air_jump_press_is_not_latency(self) -> None:
        tmp = self.tmp()
        rows = []
        x = 100.0
        for f in range(30):  # 4 px/f for 20 rows, then the decel: the last step before the vx change is 2
            rows.append({"f": f, "Hero": {"x": x, "vx": 240.0, "vy": 0.0, "floor": True, "state": "run", "facing": 1}})
            x += 4.0 if f < 20 else 2.0
        rows = rows[:21] + [{"f": 21, "Hero": {"x": x - 2.0, "vx": 120.0, "vy": 0.0, "floor": True, "state": "run", "facing": 1}}]
        (tmp / "log.json").write_text(json.dumps({"tape": "x", "rows": rows}), encoding="utf-8")
        sc = Scene(tmp)
        draws = [{"i": i, "hold": 2, "tags": [], "weapon_front": True, "sockets": {"foot_r": [8.0 - 8 * (i % 2), 0.0], "foot_l": [0.0, -8.0]}} for i in range(2)]
        sc.add_anim("run", draws, [0, 0, 1, 1], loop=True)
        sc.attacks, sc.catalog = [], {}
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        moves, _ = mc.run(tmp / "sprite.json", None, bridge=[tmp / "log.json"], speeds={"_run": 240.0}, catalog=tmp / "none.json")
        self.assertEqual({m.name: m for m in moves}["run"].results["judder"].status, mc.GREEN)
        # a jump pressed while airborne is buffered: no latency sample
        (tmp / "tapes").mkdir(exist_ok=True)
        (tmp / "tapes" / "airhop.json").write_text(json.dumps({"name": "airhop", "holds": {"jump": [[10, 12]]}}), encoding="utf-8")
        rows = [{"f": f, "Hero": {"x": 0, "vx": 0, "vy": -100.0, "floor": False, "state": "air", "facing": 1}} for f in range(30)]
        ctx = mc.Ctx(catalog={}, tapes_dir=tmp / "tapes")
        lat = mc.measure_latency([{"tape": "airhop", "rows": rows}], ctx)
        self.assertEqual(lat["jump"], [])

    # ---- plumbing ---------------------------------------------------------

    # ---- review round 2 ------------------------------------------------------

    def _moving_slash(self, speeds: dict, **atk):
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_fx()
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in dict(ATK, **atk).items() if k != "sprite_anim"})
        moves, _ = sc.run(speeds=speeds)
        return moves["slash"]

    def test_effect_left_behind_by_a_moving_move_is_red_and_a_lead_fixes_it(self) -> None:
        keep = dict(move_mode="keep", move_from_f=0, move_to_f=8, move_blend_f=4)
        still = self._moving_slash({"_dash": 1800.0})  # not moving: the same data is fine
        self.assertEqual(still.results["hitbox"].status, mc.GREEN, still.results["hitbox"].msg)
        # the hero moves 30 px per frame, the effect stays where it spawned: the rect leaves it
        mv = self._moving_slash({"_dash": 1800.0}, **keep)
        r = mv.results["hitbox"]
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("travel", r.msg)
        # a lunge (slash 3) does the same
        lunge = self._moving_slash({}, move_mode="lunge", move_speed_px_s=1800.0, move_from_f=0, move_to_f=8)
        self.assertEqual(lunge.results["hitbox"].status, mc.RED, lunge.results["hitbox"].msg)
        # spawning the effect where the hero will be one frame on puts it back under the rect
        fixed = self._moving_slash({"_dash": 1800.0}, fx_lead_f=1, **keep)
        self.assertEqual(fixed.results["hitbox"].status, mc.GREEN, fixed.results["hitbox"].msg)
        self.assertIn("cf4", " ".join(fixed.results["hitbox"].detail))

    def test_fit_report_lists_every_shipped_arc_move_and_none_is_red(self) -> None:
        md = mc.fit_report(ROOT / "assets" / "approved" / "hero" / "hero_v2.json")
        # Day 02: ferrum_slash_1..3 are aimed (kind arc_aimed, checked per aim against the rig's blade) and leave this baked-hero report
        # Night 02 A4: the dash slash leaves too: it is drawn by the rig (pixelfx dash-strike poses) with the fitted ferrum_arc_s1, like slash 1
        # Run 05: a move with an arc layer (arc_fx) leaves this report too: its hit rects are the arc sheet's own pixels
        for mid in ("ferrum_air_slash", "ferrum_up_slash", "ferrum_pogo"):
            if not mc.load_attack(ROOT / "data" / "attacks" / f"{mid}.tres").get("_arc_layer"):
                self.assertIn(f"| {mid} |", md)
        self.assertNotIn("RED", md)

    def test_fit_arcs_measures_every_ferrum_arc_from_the_strips(self) -> None:
        """Day 01 d1.fx_fit: move_proof --fit-arcs measures each Ferrum blade path (a0 -> a1 around the spawn chest, radius)."""
        import move_proof as mp
        lines = mp.fit_arcs(ROOT / "assets" / "approved" / "hero" / "hero_v2.json", write=False)
        self.assertEqual(len(lines), 6, lines)
        for ln in lines:
            self.assertIn("deg, r", ln, ln)
        # a synthetic quarter swing: tip from straight up (-90) to straight ahead (0) at r 30 around the chest
        class A:
            tick_to_frame = [0, 1, 2, 3]

            def sock(self, i: int, n: str):
                import math
                if n == "chest":
                    return (0.0, -30.0)
                a = math.radians([-120, -90, -45, 0][i])
                return (30 * math.cos(a), -30 + 30 * math.sin(a))
        f = mp.fit_arc(A(), {"startup_f": 2, "active_f": 2, "fx_spawn_f": 0, "fx_socket": "chest", "swing_dir": 1})
        self.assertEqual(f, (-90.0, 0.0, 30.0))

    def test_fx_tip_cover_per_tick_scores_each_active_tick(self) -> None:
        """Day 01 review (C1 item 1): each active tick is scored with the effect frame shown ON that tick against the tip path
        from the previous tick's drawing to this tick's (a 60 fps sheet: frame i on tick spawn + i)."""
        import numpy as np

        class A:
            ticks = 4
            tick_to_frame = [0, 1, 2, 3]

            def sock(self, i: int, n: str):
                return [(0.0, 0.0), (10.0, 0.0), (20.0, 0.0), (30.0, 0.0)][i]

        def frame(x0: int, x1: int) -> np.ndarray:
            f = np.zeros((10, 80, 4), np.uint8)
            f[4:6, x0:x1, 3] = 255  # pivot (0, 5): x is the world x
            return f

        # tick 1: frame 1 lies on the path 0..10; tick 2: frame 2 lies 40 px ahead of the blade (a smear floating ahead)
        frames = [[frame(0, 1), frame(0, 11), frame(50, 60), frame(20, 31)]]
        entry = {"fps": 60, "pivot": [0, 5], "angles": [0]}
        atk = {"startup_f": 1, "active_f": 3, "tip_socket": "weapon_tip", "swing_kind": "thrust", "fx_socket": "feet"}
        got = mc.fx_tip_cover_per_tick(atk, entry, frames, (0.0, 0.0), None, 0, A())
        self.assertEqual([t for t, _ in got], [1, 2, 3])
        self.assertEqual(got[0][1], 1.0)
        self.assertLess(got[1][1] or 0.0, 0.3)
        self.assertEqual(got[2][1], 1.0)

    def test_travel_helpers(self) -> None:
        prof = [0.0, 0.0, 10.0, 10.0, 10.0, 0.0]
        self.assertEqual(mc.travel_before(prof, 1, 4), 20.0)
        self.assertEqual(mc.travel_before(prof, 4, 2), -20.0)  # before the spawn the hero was behind
        self.assertEqual(mc.travel_before(None, 1, 4), 0.0)
        self.assertEqual(mc.fx_lead_px({"fx_lead_f": 2}, prof, 2), 20.0)
        self.assertEqual(mc.fx_lead_px({"fx_lead_f": 0}, prof, 2), 0.0)

    def test_foot_check_skips_keep_moves_and_lunge_frames(self) -> None:
        # a keep move slides at the carried dash speed: never judged (the old table said "125 px drift" for a planted foot)
        keep = self._moving_slash({"_dash": 840.0}, move_mode="keep", move_from_f=0, move_to_f=8)
        self.assertEqual(keep.results["foot"].status, mc.NA, keep.results["foot"].msg)
        self.assertIn("keep", keep.results["foot"].msg)
        # the synthetic feet never leave the ground: judged over the whole move a 3 px/f lunge is a long slide,
        # judged only outside the lunge frames it is two short planted runs
        lunge = self._moving_slash({}, move_mode="lunge", move_speed_px_s=180.0, move_from_f=2, move_to_f=9)
        r = lunge.results["foot"]
        self.assertEqual(r.status, mc.GREEN, r.msg)
        self.assertIn("lunge tick(s) not judged", r.msg)

    def _slash_with_mirror(self, data: dict | None):
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_fx()
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"})
        kw = {}
        if data is not None:
            (tmp / "mirror_log.json").write_text(json.dumps({"schema": 1, "attacks": {"slash": data}}), encoding="utf-8")
            kw["mirror"] = tmp / "mirror_log.json"
        moves, _ = sc.run(**kw)
        return moves["slash"].results["mirror"]

    def test_mirror_is_green_only_with_measured_data_and_red_when_the_measurement_is_not_a_mirror(self) -> None:
        rects_r = [[0.0, -60.0, 40.0, 50.0], [4.0, -60.0, 44.0, 50.0]]
        rects_l = [[-40.0, -60.0, 40.0, 50.0], [-48.0, -60.0, 44.0, 50.0]]
        good = {"right": {"rects": rects_r, "fx": {"pivot": [30.5, -30.5], "flip": False}},
                "left": {"rects": rects_l, "fx": {"pivot": [-30.5, -30.5], "flip": True}}}
        self.assertEqual(self._slash_with_mirror(None).status, mc.GREY)  # no data: grey
        r = self._slash_with_mirror(good)
        self.assertEqual(r.status, mc.GREEN, r.msg)
        self.assertIn("measured", r.msg)
        # a hit rect that did not flip with the hero
        bad = json.loads(json.dumps(good))
        bad["left"]["rects"] = rects_r
        r = self._slash_with_mirror(bad)
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertIn("measured", r.msg)
        # an effect that stays on the right side
        bad = json.loads(json.dumps(good))
        bad["left"]["fx"]["pivot"] = [30.5, -30.5]
        r = self._slash_with_mirror(bad)
        self.assertEqual(r.status, mc.RED, r.msg)
        self.assertTrue(any("effect pivot" in line for line in r.detail), r.detail)
        # a log that has nothing for this move: grey, not green
        self.assertEqual(self._slash_with_mirror({"right": {}, "left": {}}).status, mc.GREY)

    def test_mirror_measurement_is_used_even_without_a_strip(self) -> None:
        rects_r = [[0.0, -60.0, 40.0, 50.0]] * 2
        for left, want in (([[-40.0, -60.0, 40.0, 50.0]] * 2, mc.GREY), (rects_r, mc.RED)):
            tmp = self.tmp()
            sc = Scene(tmp)
            sc.add_fx()
            sc.add_anim("idle", slash_drawings(ANGLES, TAGS), T2F)  # an animation, but not this attack's: the attack has no strip
            sc.add_attack("slash", **{k: v for k, v in ATK.items() if k not in ("sprite_anim", "fx_id")}, sprite_anim="missing_strip")
            (tmp / "m.json").write_text(json.dumps({"schema": 1, "attacks": {"slash": {"right": {"rects": rects_r, "fx": None}, "left": {"rects": left, "fx": None}}}}), encoding="utf-8")
            moves, _ = sc.run(mirror=tmp / "m.json")
            r = moves["slash"].results["mirror"]
            self.assertEqual(r.status, want, r.msg)  # right with no strip: grey (sockets unjudged); wrong: RED already
            if want == mc.GREY:
                self.assertIn("no strip", r.msg)

    def _latency_verdict(self, cdr_for_move) -> mc.Res:
        tmp = self.tmp()
        sc = Scene(tmp)
        sc.add_fx()
        sc.add_anim("slash", slash_drawings(ANGLES, TAGS), T2F, attack_id="test.slash", phases={"startup": [0, 3], "active": [4, 5], "recovery": [6, 11]})
        sc.add_attack("slash", **{k: v for k, v in ATK.items() if k != "sprite_anim"})
        (tmp / "sprite.json").write_text(json.dumps({"schema": 1, "animations": sc.anims}), encoding="utf-8")
        (tmp / "catalog.json").write_text(json.dumps(sc.catalog), encoding="utf-8")
        rows = [self._row(f, "attack", "slash", f - 11, cdr=cdr_for_move(f - 11)) if 11 <= f < 23 else self._row(f) for f in range(40)]
        log = self._logs(tmp, {"attack": [[10, 11]]}, rows)
        moves, ctx = mc.run(tmp / "sprite.json", tmp / "atk", bridge=[log], catalog=tmp / "catalog.json")
        ctx.tapes_dir = tmp / "tapes"
        ctx.cache.clear()
        return mc.check_latency(next(m for m in moves if m.attack is not None), ctx)

    def test_attack_latency_needs_the_drawing_to_be_seen_not_just_the_move_to_start(self) -> None:
        seen = self._latency_verdict(lambda cf: f"slash:{cf}")
        self.assertEqual(seen.status, mc.GREEN, seen.msg)  # press f10, drawing appears f11: 1 frame
        for name, fn in (("Combat.dr missing", lambda cf: None), ("Combat.dr empty", lambda cf: "")):
            r = self._latency_verdict(fn)
            self.assertEqual(r.status, mc.GREY, f"{name}: {r.msg}")
            self.assertIn("drawing not seen", r.msg)

    def test_attack_latency_with_an_unchanged_drawing_label_is_not_measured(self) -> None:
        tmp = self.tmp()
        rows = [self._row(f, "attack", "s", f - 11, cdr="s:0") if 11 <= f < 20 else self._row(f, cdr="s:0") for f in range(30)]  # the label never changes
        ctx = mc.Ctx(catalog={}, tapes_dir=tmp / "tapes")
        ctx.attacks = {"s": {"id": "s", "next_id": ""}}
        lat = mc.measure_move_latency([json.loads(self._logs(tmp, {"attack": [[10, 11]]}, rows).read_text(encoding="utf-8"))], ctx)
        self.assertEqual(lat["s"][0][0], mc.NOT_SEEN, lat)
        self.assertIn("drawing not seen", lat["s"][0][1])

    def test_tres_reader(self) -> None:
        tmp = self.tmp()
        p = tmp / "a.tres"
        p.write_text('[gd_resource type="Resource" format=3]\n\n[resource]\nid = &"x"\nstartup_f = 6\nknockback_px_s = Vector2(120, -40.5)\n'
                     'fx_hit_f = PackedInt32Array(4, 5)\nhit_rects = Array[Rect2]([Rect2(1, 2, 3, 4), Rect2(5, 6, 7, 8)])\nsource = "a b"\nflag = true\n', encoding="utf-8")
        d = mc.parse_tres(p)
        self.assertEqual(d["id"], "x")
        self.assertEqual(d["startup_f"], 6)
        self.assertEqual(d["knockback_px_s"], [120, -40.5])
        self.assertEqual(d["fx_hit_f"], [4, 5])
        self.assertEqual(d["hit_rects"], [[1, 2, 3, 4], [5, 6, 7, 8]])
        self.assertIs(d["flag"], True)

    def test_real_attack_files_parse(self) -> None:
        for f in sorted((ROOT / "data" / "attacks").glob("*.tres")):
            d = mc.load_attack(f)
            self.assertTrue(d["id"], f.name)
            self.assertGreater(mc.attack_total(d), 0)

    def test_pick_variant_matches_fx_spawner(self) -> None:
        entry = {"angles": [-45, 0, 45]}
        self.assertEqual(mc.pick_variant(entry, 1, 40.0), (45.0, False))
        self.assertEqual(mc.pick_variant(entry, -1, 0.0), (0.0, True))
        self.assertEqual(mc.pick_variant(entry, 1, -80.0), (-45.0, False))

    def test_hero_v1_flat_format_runs_without_crashing(self) -> None:
        sprite = ROOT / "assets" / "approved" / "hero" / "hero_v1.json"
        if not sprite.exists():
            self.skipTest("hero_v1 is gone")
        moves, _ = mc.run(sprite, None)
        names = {m.name for m in moves}
        self.assertIn("idle", names)
        for m in moves:
            for c, r in m.results.items():
                self.assertNotIn("crashed", r.msg, f"{m.name}.{c}: {r.msg}")
        idle = {m.name: m for m in moves}["idle"]
        self.assertEqual(idle.results["pops"].status, mc.GREEN)

    def test_grey_is_never_green(self) -> None:
        moves, _ = make_slash(self.tmp(), atk={"hit_rects": []})
        self.assertEqual(moves["slash"].results["hitbox"].status, mc.GREY)
        self.assertEqual(moves["slash"].status(), mc.GREY)

    def test_markdown_and_onion_skin(self) -> None:
        tmp = self.tmp()
        moves, ctx = make_slash(tmp)
        import move_proof
        mv = moves["slash"]
        p = move_proof.onion_skin(mv.anim, mv.attack, tmp / "onion.png", catalog=ctx.catalog)
        self.assertTrue(p.exists())
        with Image.open(p) as im:
            self.assertGreater(im.width, CELL[0] * 4 - 1)
        md = mc.render_markdown(list(moves.values()), "synthetic")
        self.assertIn("| slash |", md)
        self.assertIn("GREEN", md)


if __name__ == "__main__":
    unittest.main()

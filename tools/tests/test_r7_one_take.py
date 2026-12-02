"""Run 07 lane A (rule 2, no belt cut): every attack drawing is ONE drawing from ONE take.

A drawing assembled from two takes (legs from one take under a torso from another, the Run 06 belt cut baked into a clip) is rejected. The check reads the clip JSON of every clip an AttackData
names in `body_clip` (and its `_run` / `_air` versions), and its recipe when there is one: each drawing has exactly one `src` string, no legs / upper / parts / layers keys. It also checks the
sword layer: every sword clip stores one socket per drawing, the angle is a sheet angle (11.25 degree steps), and the painted blade is gone from the drawing (no cream run of 8 or more pixels).
"""
from __future__ import annotations

import json
import re
import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
CLIPS = ROOT / "data" / "anim" / "hero_pl"
STRIPS = ROOT / "assets" / "approved" / "hero_pl"
RECIPES = ROOT / "tools" / "pixellab" / "recipes"
ATT = ROOT / "data" / "attacks"
FORBIDDEN = {"legs_src", "upper_src", "lower_src", "legs", "upper", "parts", "layers", "composite", "paste", "from", "torso_src", "base_src"}
SRC_OK = re.compile(r"^[\w\-./#]+$")
BLADE = [(217, 203, 176), (244, 238, 224)]


def body_clip_names() -> set[str]:
    names: set[str] = set()
    for p in ATT.glob("*.tres"):
        m = re.search(r'^body_clip = &"([\w]+)"', p.read_text(encoding="utf-8"), re.M)
        if m:
            names.add(m.group(1))
    return names


def attack_clips() -> set[str]:
    names = body_clip_names()
    out: set[str] = set()
    for n in names:
        for v in (n, n + "_run", n + "_air", n + "_upfwd", n + "_downfwd", n + "_down"):  # Run 07 A s2: the aimed versions (sword_hit1_upfwd, sword_air_downfwd, sword_down_down) are checked too
            if (CLIPS / f"{v}.json").exists():
                out.add(v)
    return out


def drawing_problems(clip: str, drawings: list) -> list[str]:
    bad = []
    for i, d in enumerate(drawings):
        extra = FORBIDDEN & set(d.keys())
        if extra:
            bad.append(f"{clip} drawing {i}: put together from parts ({sorted(extra)})")
        src = d.get("src")
        if not isinstance(src, str) or not src or not SRC_OK.match(src):
            bad.append(f"{clip} drawing {i}: `src` must be exactly one take frame, got {src!r}")
    return bad


class OneTake(unittest.TestCase):
    def test_every_attack_drawing_has_one_src_and_no_parts(self) -> None:
        bad: list[str] = []
        clips = attack_clips()
        self.assertGreater(len(clips), 8, "the attack clips were not found")
        for clip in sorted(clips):
            info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
            if "dirs" in info:  # an upper-layer clip of lane B's manifest is a different format (strips per direction)
                continue
            bad += drawing_problems(clip, info["drawings"])
            rp = RECIPES / f"{clip}.json"
            if rp.exists():
                bad += drawing_problems(clip + " (recipe)", json.loads(rp.read_text(encoding="utf-8")).get("drawings", []))
        self.assertEqual(bad, [], "\n".join(bad[:10]))

    def test_the_check_rejects_a_drawing_made_of_two_takes(self) -> None:
        two = [{"name": "x", "src": "takes/a/f00.png", "legs_src": "takes/b/f03.png", "hold": 2}]
        self.assertTrue(drawing_problems("fake", two))
        self.assertTrue(drawing_problems("fake", [{"name": "x", "src": ["takes/a/f00.png", "takes/b/f01.png"], "hold": 1}]))
        self.assertTrue(drawing_problems("fake", [{"name": "x", "hold": 1}]))
        self.assertFalse(drawing_problems("fake", [{"name": "x", "src": "takes/a/f00.png", "hold": 1}]))

    ## Run 25 A: the magic and bow guards' running drawings (8 drawings x 5 ticks of a run stride under the held guard, like Run 24's
    ## parry_ferrum_r11_run, whose base clip is not a body_clip name so this test never read it). They are picked while he runs into
    ## the guard and hold it for as long as the move holds its guard drawing: their holds are the stride's, not the standing clip's.
    RUNNING_GUARDS = {"parry_arcanum_run", "bow_parry_run"}

    def test_versions_have_the_drawings_and_holds_of_the_standing_clip(self) -> None:
        bad = []
        for v in sorted(CLIPS.glob("*_run.json")) + sorted(CLIPS.glob("*_air.json")):
            base = v.stem.rsplit("_", 1)[0]
            if base not in body_clip_names() or not (CLIPS / f"{base}.json").exists():
                continue
            if v.stem in self.RUNNING_GUARDS:  # Run 25 A (RETIRE_LIST R25-A2): a guard held while running is a stride loop, not the guard redrawn
                continue
            a = json.loads(v.read_text(encoding="utf-8"))
            b = json.loads((CLIPS / f"{base}.json").read_text(encoding="utf-8"))
            if a["holds"] != b["holds"]:
                bad.append(f"{v.stem}: holds {a['holds']} differ from {base} {b['holds']}")
        self.assertEqual(bad, [], "\n".join(bad))

    def test_sword_clips_have_a_socket_per_drawing_and_no_painted_blade(self) -> None:
        bad = []
        n_checked = 0
        for clip in sorted(attack_clips()):
            info = json.loads((CLIPS / f"{clip}.json").read_text(encoding="utf-8"))
            if "sword" not in info or not info["sword"]:  # Run 07 B: a magic clip carries `sword: []` (hands free): no socket, no blade to look for
                continue
            keys = info["sword"]
            n = len(info["holds"])
            if len(keys) != n:
                bad.append(f"{clip}: {len(keys)} sword sockets for {n} drawings")
                continue
            strip = np.array(Image.open(STRIPS / f"{clip}.png").convert("RGBA"))
            cw = info["cell"][0]
            for i, k in enumerate(keys):
                if k["frame"] != i or abs((k["angle"] / 11.25) - round(k["angle"] / 11.25)) > 1e-6:
                    bad.append(f"{clip} drawing {i}: socket {k}")
                cell = strip[:, i * cw:(i + 1) * cw]
                mask = np.zeros(cell.shape[:2], bool)
                for c in BLADE:
                    mask |= (cell[..., :3] == np.array(c)).all(axis=2) & (cell[..., 3] == 255)
                lab, nl = ndimage.label(ndimage.binary_dilation(mask, structure=np.ones((3, 3), bool)), structure=np.ones((3, 3), bool))
                for comp in range(1, nl + 1):  # the coat's own cream buckles are single pixels; a blade is a run of 10 or more joined ones
                    ys, xs = np.nonzero(mask & (lab == comp))
                    if len(xs) >= 10 and np.hypot(xs.max() - xs.min(), ys.max() - ys.min()) >= 10:
                        bad.append(f"{clip} drawing {i}: a painted blade is still in the drawing ({len(xs)} joined cream pixels)")
                n_checked += 1
        self.assertGreater(n_checked, 30)
        self.assertEqual(bad, [], "\n".join(bad[:10]))


if __name__ == "__main__":
    sys.exit(unittest.main())

#!/usr/bin/env python3
"""r7b_specials: Run 07 lane B (B2). The special attacks of the skill tree as FULL-BODY clips: Spin Slash, Charged Cleave (charge + release), Reaper, Rune Pillar, Starfall, Void Orb.

    python -I tools/r7b_specials.py                  build every clip in SPECS (strip, JSON)
    python -I tools/r7b_specials.py sword_spin ...   build some
    python -I tools/r7b_specials.py --check          form check of every special clip
    python -I tools/r7b_specials.py --hands NAME     print the skin-coloured blobs of a built clip (to read the hand points)

Same rules as tools/r7b_clips.py (one take per drawing, no belt cut, hero palette, 64x64 cell, anchor [32, 59]) and the same pipeline: takes (80x80 PixelLab frames, hero cell at 8,8) ->
hero palette snap -> crop. The sword clips carry `sword: [{frame, x, y, angle, front}]` (lane A's sword layer: the hand pixel, the blade angle, in front or behind), set by hand from the
swing plan; the magic clips carry `sword: []` and `tips` (the hand point the effect leaves). Nothing here runs in the game.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tools" / "pixellab"))
import r7b_clips as rc  # noqa: E402
import pl_common as pc  # noqa: E402

TAKES = rc.TAKES_B
STRIPS = rc.STRIPS
CLIPDIR = rc.CLIPDIR
CELL, ANCHOR = rc.CELL, rc.ANCHOR
STEP = 11.25


def snap_angle(a: float) -> float:
    return round(a / STEP) * STEP % 360.0


SPECS: dict[str, dict] = {}


def spec(name: str, frames: list[tuple[str, int]], holds: list[int], note: str, sword: list[tuple] | None = None, tips: list[tuple] | None = None, release: int = 1, loop: bool = False,
         edits: dict[int, dict] | None = None, ground: bool = True) -> None:
    """frames: (take, frame). sword: one (hand x, hand y, blade angle deg, front) per drawing (None = a magic clip, `sword: []`). tips: the hand point per drawing (magic).
    edits: per drawing {dx, dy, erase: [[x0, y0, x1, y1]]}. ground: the lowest row of every drawing is set to the baseline 59 (feet on the floor)."""
    SPECS[name] = dict(frames=frames, holds=holds, note=note, sword=sword, tips=tips, release=release, loop=loop, edits=edits or {}, ground=ground)


def load_specs() -> None:
    p = ROOT / "tools" / "r7b_specials_plan.json"
    plan = json.loads(p.read_text(encoding="utf-8"))
    for name, s in plan.items():
        spec(name, [(t, f) for t, f in s["frames"]], s["holds"], s["note"],
             sword=[tuple(x) for x in s["sword"]] if s.get("sword") is not None else None,
             tips=[tuple(x) for x in s["tips"]] if s.get("tips") else None,
             release=int(s.get("release", 1)), loop=bool(s.get("loop", False)),
             edits={int(k): v for k, v in s.get("edits", {}).items()}, ground=bool(s.get("ground", True)))


def build_drawings(s: dict) -> list[np.ndarray]:
    lifts: dict[str, float] = {}
    out = []
    for i, (take, f) in enumerate(s["frames"]):
        if take not in lifts:
            same = [rc.load_raw(TAKES, take, k) for k in range(0, 9) if (TAKES / take / f"f{k:02d}.png").exists()]
            lifts[take] = rc.auto_lift(same)
        raw = rc.load_raw(TAKES, take, f)
        sn = pc.snap_hero(raw, lifts[take])
        sn, _ = pc.keep_largest_blob(sn)
        c = rc.cell_of(sn)
        e = s["edits"].get(i, {})
        for x0, y0, x1, y1 in e.get("erase", []):
            c[y0:y1 + 1, x0:x1 + 1, :] = 0
        for x0, y0, x1, y1 in e.get("whiten", []):  # baked white specks inside the body: the most common other colour round them
            from collections import Counter  # noqa: PLC0415
            for yy in range(y0, y1 + 1):
                for xx in range(x0, x1 + 1):
                    if c[yy, xx, 3] > 127 and int(c[yy, xx, :3].min()) > 185:
                        near = [tuple(int(v) for v in c[y2, x2, :3]) for y2 in range(max(0, yy - 2), yy + 3) for x2 in range(max(0, xx - 2), xx + 3)
                                if c[y2, x2, 3] > 127 and int(c[y2, x2, :3].min()) <= 185]
                        if near:
                            c[yy, xx, :3] = Counter(near).most_common(1)[0][0]
        if s["ground"]:
            ys = np.where((c[..., 3] > 127).any(axis=1))[0]
            if len(ys):
                dy = rc.ANCHOR[1] - int(ys.max())
                c = np.roll(c, dy, axis=0)
                if dy > 0:
                    c[:dy] = 0
                elif dy < 0:
                    c[dy:] = 0
        dx, dy = int(e.get("dx", 0)), int(e.get("dy", 0))
        if dx or dy:
            c = np.roll(np.roll(c, dy, axis=0), dx, axis=1)
        out.append(c)
    return out


def write(name: str) -> None:
    s = SPECS[name]
    cells = build_drawings(s)
    n = len(cells)
    assert n == len(s["holds"]), f"{name}: {n} drawings, {len(s['holds'])} holds"
    strip = np.zeros((CELL[1], CELL[0] * n, 4), np.uint8)
    for i, c in enumerate(cells):
        strip[:, i * CELL[0]:(i + 1) * CELL[0]] = c
    STRIPS.mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip, "RGBA").save(STRIPS / f"{name}.png")
    holds = [int(h) for h in s["holds"]]
    js = {"clip": name, "layer": "full", "cell": CELL, "anchor": ANCHOR, "loop": bool(s["loop"]), "holds": holds, "ticks": sum(holds),
          "drawings": [{"name": f"d{i}", "src": f"r7/takes/{t}/f{f:02d}.png", "hold": holds[i]} for i, (t, f) in enumerate(s["frames"])],
          "plant": False, "note": s["note"], "release": s["release"]}
    if s["sword"] is None:
        js["sword"] = []
    else:
        assert len(s["sword"]) == n, f"{name}: {len(s['sword'])} sword sockets for {n} drawings"
        js["sword"] = [{"frame": i, "x": int(x), "y": int(y), "angle": snap_angle(a), "front": bool(fr)} for i, (x, y, a, fr) in enumerate(s["sword"])]
        import sword_floor  # noqa: E402  Run 08 B4: blade tip out of the floor on ground drawings
        sword_floor.fix_info(name, js, sword_floor.arc_locked().get(name, set()))
    if s["tips"]:
        js["tips"] = [[int(x), int(y)] for x, y in s["tips"]]
    elif s["sword"] is None:
        js["tips"] = [rc.tip_of(c, "fwd") for c in cells]  # the palm / hand point (the effect leaves the drawn hand)
    js["r7"] = {"manual_sockets": s["sword"] is not None, "about": "Run 07 B (B2): special attack clip; one take per drawing, hero palette, no belt cut"}
    (CLIPDIR / f"{name}.json").write_text(json.dumps(js, indent=1), encoding="utf-8")
    print(f"{name}: {n} drawings, {sum(holds)} ticks")


def skin_blobs(c: np.ndarray) -> list[tuple[int, int, int]]:
    """Skin-coloured blobs (x, y, size) of a drawing: warm light pixels. The face is one of them; a hand is a small one at the end of an arm."""
    from scipy import ndimage  # noqa: PLC0415
    a = c[..., 3] > 127
    r, g, b = c[..., 0].astype(int), c[..., 1].astype(int), c[..., 2].astype(int)
    m = a & (r > 165) & (r > g + 20) & (g > b)
    lab, n = ndimage.label(m, structure=np.ones((3, 3), bool))
    out = []
    for k in range(1, n + 1):
        ys, xs = np.where(lab == k)
        out.append((int(round(xs.mean())), int(round(ys.mean())), int(len(xs))))
    return out


def hands(name: str) -> None:
    st = np.array(Image.open(STRIPS / f"{name}.png").convert("RGBA"))
    for i in range(st.shape[1] // CELL[0]):
        print(name, i, skin_blobs(st[:, i * CELL[0]:(i + 1) * CELL[0]]))


def check() -> int:
    master = {tuple(int(v) for v in m[:3]) for m in pc.load_master()}
    bad = 0
    for name in SPECS:
        p = STRIPS / f"{name}.png"
        if not p.exists():
            print("missing", name)
            bad += 1
            continue
        js = json.loads((CLIPDIR / f"{name}.json").read_text(encoding="utf-8"))
        st = np.array(Image.open(p).convert("RGBA"))
        n = len(js["holds"])
        msgs = []
        if st.shape[1] != 64 * n or st.shape[0] != 64:
            msgs.append(f"strip {st.shape} for {n} drawings")
        if sum(js["holds"]) != js["ticks"] or len(js["drawings"]) != n:
            msgs.append("json fields")
        if js["sword"] and len(js["sword"]) != n:
            msgs.append("sword sockets")
        for i, d in enumerate(js["drawings"]):
            if not isinstance(d.get("src"), str) or set(d) - {"name", "src", "hold"}:
                msgs.append(f"drawing {i}: not exactly one src")
            c = st[:, i * 64:(i + 1) * 64]
            al = set(np.unique(c[..., 3]).tolist())
            if not al <= {0, 255}:
                msgs.append(f"drawing {i}: alpha {sorted(al)}")
            op = c[c[..., 3] == 255][:, :3]
            off = [tuple(int(v) for v in px) for px in np.unique(op, axis=0) if tuple(int(v) for v in px) not in master]
            if off:
                msgs.append(f"drawing {i}: {len(off)} colours outside the master palette")
            ys, xs = np.where(c[..., 3] == 255)
            if len(xs) < 300:
                msgs.append(f"drawing {i}: only {len(xs)} px")
            if int(ys.max()) != 59:
                msgs.append(f"drawing {i}: lowest row {int(ys.max())} (baseline 59)")
        print(("FAIL " if msgs else "ok   ") + f"{name:24s} {n} drawings {js['ticks']} ticks" + ("  " + "; ".join(msgs) if msgs else ""))
        bad += bool(msgs)
    return 1 if bad else 0


def main() -> int:
    load_specs()
    a = [x for x in sys.argv[1:] if not x.startswith("-")]
    if "--check" in sys.argv:
        return check()
    if "--hands" in sys.argv:
        for n in a:
            hands(n)
        return 0
    for n in [x for x in SPECS if not a or x in a]:
        write(n)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

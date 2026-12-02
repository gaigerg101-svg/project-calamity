#!/usr/bin/env python3
"""special_version: builds the running (`_run`) or air (`_air`) version of a special's body clip from PixelLab frames (Run 10 lane A, brief item 5:
"running and air versions of the six specials so none slides more than 1.5 px/tick"). HeroPLVisual picks `<clip>_run` when he runs into the
move and `<clip>_air` in the air (Run 07 rule), and the running version gets the attack foot lock.

    python -I tools/pixellab/pops/special_version.py <base clip> <_run|_air> <frame.png> [<frame.png> ...]
One frame per drawing of the base clip, in order (same holds, so the move's timing is untouched). Frames are snapped to the idle's colours
(alpha 0/255), cleaned of specks, and installed as assets/approved/hero_pl/<base><suffix>.png + data/anim/hero_pl/<base><suffix>.json.
Sockets: the base's hand points (`tips`, the magic cast point) and sword keys (`sword`: x, y = the hand) move to the nearest hand-coloured
pixel of the new drawing within 12 px; the sword's angle and front / behind stay the base's (the blade swings the same way).
"""
from __future__ import annotations

import copy
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import clip_measure as cm  # noqa: E402
import insert_drawings as ins  # noqa: E402
import speck  # noqa: E402
import pl_common as pc  # noqa: E402

HAND = [(0xB0, 0x8D, 0x57), (0xD9, 0xCB, 0xB0)]  # the idle's skin / hand colours after the snap


def drop_cream(f: np.ndarray) -> np.ndarray:
    """Baked stars and glints snap to the idle's cream (d9cbb0, 2 px on the idle): cream clusters of 3 px or more are effects, not him."""
    from scipy import ndimage  # noqa: PLC0415
    m = (f[..., 0] == 0xD9) & (f[..., 1] == 0xCB) & (f[..., 2] == 0xB0) & (f[..., 3] > 127)
    lab, n = ndimage.label(m, structure=np.ones((3, 3)))
    out = f.copy()
    for i in range(1, n + 1):
        cc = lab == i
        if cc.sum() >= 3:
            out[cc] = 0
    return out


def near_hand(f: np.ndarray, x: float, y: float, r: float = 12.0) -> tuple[int, int] | None:
    m = np.zeros(f.shape[:2], bool)
    for c in HAND:
        m |= (f[..., 0] == c[0]) & (f[..., 1] == c[1]) & (f[..., 2] == c[2]) & (f[..., 3] > 127)
    ys, xs = np.nonzero(m)
    if len(xs) == 0:
        return None
    d = np.hypot(xs - x, ys - y)
    i = int(d.argmin())
    return (int(xs[i]), int(ys[i])) if d[i] <= r else None


def main() -> int:
    base, suf = sys.argv[1], sys.argv[2]
    frames = [Path(p).resolve() for p in sys.argv[3:] if not p.startswith("--")]
    forced = None
    bright = 9.0
    for p in sys.argv[3:]:
        if p.startswith("--drop-bright="):
            bright = float(p[14:])  # raw pixels lighter than this (OKLab L) are baked stars / glints: erased before the snap
        if p.startswith("--holds="):
            forced = json.loads(p[8:])  # the drawings' holds, worked out to put the take's strike on the move's blow tick
    info = json.loads((cm.CLIPS / f"{base}.json").read_text(encoding="utf-8"))
    cw, ch = info["cell"]
    n = len(info["holds"])
    m = len(frames)
    # m == n: one frame per standing drawing, same holds. m > n: more drawings than the standing clip (a 16-frame take), spread evenly over the
    # move's ticks; HeroPLVisual then picks the version's drawing by the move's own tick (MoveRunner.frame), so the stride keeps its pace.
    tot = sum(int(h) for h in info["holds"])
    holds = list(info["holds"]) if m == n else [tot // m + (1 if i < tot % m else 0) for i in range(m)]
    if forced is not None:
        assert len(forced) == m and sum(forced) == tot, (len(forced), m, sum(forced), tot)
        holds = [int(h) for h in forced]
    t2f = [i for i, h in enumerate(info["holds"]) for _ in range(int(h))]
    starts = [sum(holds[:i]) for i in range(m)]
    base_of = list(range(n)) if m == n else [t2f[min(t, len(t2f) - 1)] for t in starts]
    idle = np.array(Image.open(cm.STRIPS / "idle.png").convert("RGBA"))
    cols = np.array(sorted({tuple(int(v) for v in p) for p in idle[idle[..., 3] > 127][:, :3]}), dtype=np.uint8)
    cells = []
    for p in frames:
        a = np.array(Image.open(p).convert("RGBA"))
        assert a.shape[:2] == (ch, cw), (p, a.shape)
        if bright < 9.0:
            lab = pc.srgb_to_oklab(a[..., :3].astype(np.float64))
            a = a.copy()
            a[(lab[..., 0] > bright) & (a[..., 3] > 127)] = 0
        s = ins.snap(a, cols)
        s = drop_cream(s)
        s, _ = pc.keep_largest_blob(s, grow=0 if "--grow0" in sys.argv else 1)  # baked stars / sparks / arc pieces that do not touch him go (rule 15)
        s, _ = speck.clean(s, cw)
        cells.append(s)
    strip = np.zeros((ch, cw * m, 4), np.uint8)
    for i, c in enumerate(cells):
        strip[:, i * cw:(i + 1) * cw] = c
    out = copy.deepcopy(info)
    out["clip"] = base + suf
    out["note"] = f"Run 10 A: the {'running' if suf == '_run' else 'air'} version of {base} (tools/pixellab/pops/special_version.py), " + ("same holds" if m == n else f"{m} drawings over the move's {tot} ticks (drawn by the move's tick)")
    out["drawings"] = [{"name": f"{suf[1:]}_{i}", "src": str(p.relative_to(cm.ROOT)).replace("\\", "/"), "hold": h} for i, (p, h) in enumerate(zip(frames, holds))]
    out["base_of"] = base_of  # the standing drawing each one stands for (sockets came from it)
    out["holds"] = holds
    out["ticks"] = tot
    moved = []
    if info.get("tips"):
        tips = []
        for i in range(m):
            tp = info["tips"][min(base_of[i], len(info["tips"]) - 1)]
            h = near_hand(cells[i], float(tp[0]), float(tp[1]))
            tips.append(list(h) if h else list(tp))
            moved.append("tip%d:%s" % (i, "hand" if h else "kept"))
        out["tips"] = tips
    if info.get("sword"):
        sw = []
        keys = {int(k["frame"]): k for k in info["sword"]}
        for i in range(m):
            k = keys.get(base_of[i], info["sword"][min(base_of[i], len(info["sword"]) - 1)])
            k2 = dict(k)
            k2["frame"] = i
            h = near_hand(cells[i], float(k["x"]), float(k["y"]), 30.0)  # a sword must sit on a fist
            if h:
                k2["x"], k2["y"] = h
            op = cells[i][..., 3] > 127
            if not op[int(k2["y"]), int(k2["x"])]:  # the socket must be a pixel of him (the paper doll's hand socket reads it)
                ys, xs = np.nonzero(op)
                j = int(np.hypot(xs - float(k2["x"]), ys - float(k2["y"])).argmin())
                k2["x"], k2["y"] = int(xs[j]), int(ys[j])
            sw.append(k2)
            moved.append("sword%d:%s" % (i, "hand" if h else "kept"))
        out["sword"] = sw
    for key in ("feet_x", "rear_x", "front_foot_x"):
        out.pop(key, None)
    Image.fromarray(strip).save(cm.STRIPS / f"{base}{suf}.png")
    (cm.CLIPS / f"{base}{suf}.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    ic = cm.idle_colours()
    rows = [cm.measure(c, tuple(info["anchor"]), ic) for c in cells]
    print(f"{base}{suf}: {m} drawings, holds {holds}, h {min(r['h'] for r in rows)}-{max(r['h'] for r in rows)}, leather {min(r['leather'] for r in rows)}-{max(r['leather'] for r in rows)}, "
          f"trim {min(r['trim'] for r in rows)}-{max(r['trim'] for r in rows)}; {' '.join(moved)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

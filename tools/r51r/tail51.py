"""Run 51 R (the brief's last leftover: the tail sweep's rise, 6-10 px a drawing): Run 50's n_tail (tools/r50n/tracks_new.py, imported READ ONLY) with
its rise re-timed at an EVEN speed in space. Run 50's rise is already on ones (ticks 2-23), so its 6.4-10.0 px a drawing is the angle-linear track's
uneven tip speed (the tip of a 5-link tail moves fastest late in the swing), not missing drawings. Here the tail's track time is re-mapped over the
tell's first 24 ticks so the largest part move is about the same every tick (eased in over the first ticks, out into the coil), and the rise also uses
ticks 0-1 (Run 50 held the rest drawing 2 ticks): 23 + 1 drawings instead of 22 + 1. The hot moment (tick 24 = the snap), the tell (60), the strike and
recover are Run 50's to the tick; the body keeps Run 50's time. 54 drawings x 301 px = one sheet row (16254 px).
-> assets/bosses/rimefang_r51/n_tail{,_red} (served with R51 TRANSITIONS ON).

  python tools/r51r/tail51.py --meter     per-tick largest part move, Run 50 vs this
  python tools/r51r/tail51.py             write the clip + proofs/r51/r/strip_n_tail_rise_on_above_main.png
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "tools/r50n"))
import tracks_new as T  # noqa: E402

OUT = ROOT / "assets/bosses/rimefang_r51"
PROOF = ROOT / "proofs/r51/r"
RISE_END = T.HOT_T  # 24: the snap's first drawing (the hot cue) stays on this tick
# the speed of each tick's step (1..24) relative to the middle: eased in from the plant, eased out into the coil (Run 50's last rise tick was 3 px)
EASE_IN = [0.45, 0.8]
EASE_OUT = [0.8, 0.4]


class Warped:
    """The tail track read at re-mapped times over [0, RISE_END]; identity after (the snap, the quiver, the whip: Run 50's)."""

    def __init__(self, track, umap: list[float]) -> None:
        self.track = track
        self.umap = umap  # umap[k] = the track time drawn at game tick k (k = 0..RISE_END)

    def at(self, t: float):
        if t >= RISE_END:
            return self.track.at(t)
        k0 = int(np.floor(max(0.0, t)))
        f = max(0.0, t) - k0
        u = self.umap[k0] + (self.umap[min(RISE_END, k0 + 1)] - self.umap[k0]) * f
        return self.track.at(u)


def _arc(base: dict, step: float = 0.05) -> tuple[np.ndarray, np.ndarray]:
    """Cumulative largest-part move along the rise's track time (the meter's own measure, summed on a fine step)."""
    us = np.arange(0.0, RISE_END + 1e-9, step)
    L = [0.0]
    prev = T._pts(T._pose(base, 0.0))
    for u in us[1:]:
        cur = T._pts(T._pose(base, float(u)))
        L.append(L[-1] + T._jump(prev, cur)[0])
        prev = cur
    return us, np.array(L)


def _greedy(base: dict, d: float) -> list[float]:
    """Each tick k the tail's track time goes as far as the meter allows: the largest part move from tick k-1's drawing (the body at its own game tick,
    the tail at u[k-1]) <= d * the tick's ease weight (a bisection on u)."""
    w = EASE_IN + [1.0] * (RISE_END - len(EASE_IN) - len(EASE_OUT)) + EASE_OUT
    tail = base["tail"]
    um = [0.0]

    def pts(k: int, u: float) -> dict:
        sp = {"body": base["body"], "warp": base["warp"], "tail": _Fixed(tail, u)}
        return T._pts(T._pose(sp, float(k)))

    prev = pts(0, 0.0)
    for k in range(1, RISE_END + 1):
        lo, hi = um[-1], float(RISE_END)
        if T._jump(prev, pts(k, hi))[0] <= d * w[k - 1]:
            lo = hi
        else:
            for _ in range(14):
                mid = 0.5 * (lo + hi)
                if T._jump(prev, pts(k, mid))[0] <= d * w[k - 1]:
                    lo = mid
                else:
                    hi = mid
        um.append(lo)
        prev = pts(k, lo)
    return um


class _Fixed:
    def __init__(self, track, u: float) -> None:
        self.track, self.u = track, u

    def at(self, t: float):
        return self.track.at(self.u)


def umap_even(base: dict) -> list[float]:
    """The smallest even step d whose greedy rise reaches the coil (track time RISE_END) on tick RISE_END."""
    lo, hi = 4.0, 12.0
    best = _greedy(base, hi)
    for _ in range(9):
        mid = 0.5 * (lo + hi)
        um = _greedy(base, mid)
        if um[-1] >= RISE_END - 0.02:
            hi, best = mid, um
        else:
            lo = mid
    print(f"  even step {hi:.2f} px (track time at tick {RISE_END}: {best[-1]:.2f})")
    best[-1] = float(RISE_END)
    return best


def spec() -> dict:
    base = {"body": T.body_tracks(), "tail": T.tail_track(), "warp": T.tail_body_warp}
    um = umap_even(base)
    rise = list(range(1, RISE_END))  # a drawing every tick 1..23 (drawing 0 = the rest drawing at tick 0, held 1)
    settle = T.spaced(base, T.TELL_F + 14, T.TELL_F + 40, 8.0)
    hs = {"tell": [1] + [1] * len(rise) + [1, 1, 1] + [7, 7, 7, 6] + [3, 2, 1], "strike": list(T.HOLDS["strike"]),
          "recover": T._holds_from(settle, T.TELL_F + 40) + [4]}
    assert sum(hs["tell"]) == T.TELL_F and sum(hs["recover"]) == 30, hs
    n_rise = 1 + len(rise)
    nt, ns, nr = len(hs["tell"]), len(hs["strike"]), len(hs["recover"])
    s0 = nt
    tail = Warped(T.tail_track(), um)
    return {
        "name": "n_tail", "body": base["body"], "tail": tail, "warp": T.tail_body_warp, "ticks": T._ticks(hs),
        "holds": hs["tell"] + hs["strike"] + hs["recover"],
        "mirror": set(range(s0 + 4, nt + ns + nr)), "front_tail": {s0 + 3, s0 + 4},
        "smear": {s0: (s0 - 1, s0, (-14.0, -10.0)), s0 + 3: (s0 + 2, s0 + 3, (0.0, 8.0)), s0 + 4: (s0 + 3, s0 + 4, (0.0, 6.0)),
                  s0 + 6: (s0 + 5, s0 + 6, (0.0, 4.0)), s0 + 7: (s0 + 6, s0 + 7, (6.0, 0.0))},
        "ghost": {s0 - 1: (57.0, 58.0), s0: (59.0, 59.5), s0 + 1: (60.0, 60.5), s0 + 2: (61.0, 61.5),
                  n_rise + 1: (24.3, 24.6), n_rise + 2: (25.3, 25.6), n_rise + 3: (26.3, 26.6)},
        "events": {"tell_end": nt, "strike_on": nt, "strike_off": nt + ns, "recover_end": nt + ns + nr - 1},
        "tempo": {"first": [T.TELL_F, 14, 30], "learned": [T.TELL_F, 14, 30]},
        "extra": {"turn": s0 + 4, "low": [s0 + 1, s0 + 6], "hot_k": T.HOT_T / T.TELL_F,
                  "keys": {"hot": n_rise + 3, "coil": list(range(n_rise + 3, nt - 3)), "hit": s0 + 5},
                  "smears": [n_rise + 1, n_rise + 2, nt - 1, s0, s0 + 1, s0 + 3, s0 + 4, s0 + 6, s0 + 7], "reach_px": 0},
    }


def per_tick(sp: dict, a: int, b: int) -> list[float]:
    """The largest part move at every game tick a+1..b (the drawing on screen at each tick, as the holds show it)."""
    seq = []
    for i, h in enumerate(sp["holds"]):
        seq += [i] * h
    ticks = sp["ticks"]
    out = []
    prev = T._pts(T._pose(sp, ticks[seq[a]]))
    for k in range(a + 1, b + 1):
        cur = T._pts(T._pose(sp, ticks[seq[k]]))
        out.append(round(T._jump(prev, cur)[0], 1))
        prev = cur
    return out


def main() -> None:
    T._rig()
    old = T.n_tail_spec()
    new = spec()
    po, pn = per_tick(old, 0, RISE_END), per_tick(new, 0, RISE_END)
    print("rise, largest part move per tick 1..24 (px)")
    print("  Run 50:", po, "max", max(po))
    print("  R51:   ", pn, "max", max(pn))
    print("  drawings", len(new["holds"]), "ticks", sum(new["holds"]), "events", new["events"], "keys", new["extra"]["keys"]["hot"], new["extra"]["keys"]["hit"])
    if "--meter" in sys.argv:
        return
    frames, poses, tips, shifts = T.build(new)
    T.write(new, frames, poses, shifts, tips, OUT)
    for nm in ("n_tail", "n_tail_red"):
        p = OUT / f"{nm}.json"
        d = json.loads(p.read_text(encoding="utf-8"))
        d["spec"] = "tools/r51r/tail51.py"
        d["source"] = "Run 50's n_tail rig bake (tools/r50n/tracks_new.py) with the rise re-timed at an even speed (tools/r51r/tail51.py, Run 51 R)"
        p.write_text(json.dumps(d, separators=(",", ":")), encoding="utf-8", newline="\n")
    w = np.array(Image.open(OUT / "n_tail.png")).shape[1]
    print("-> assets/bosses/rimefang_r51/n_tail{,_red}:", len(frames), "drawings, sheet", w, "px wide")
    # the per-tick look: ticks 0-29, this (top) above Run 50's shipped clip (bottom)
    ofr, _, _, _ = T.build(old)
    PROOF.mkdir(parents=True, exist_ok=True)
    rows = []
    for sp, fr in ((new, frames), (old, ofr)):
        tmp = PROOF / "_tmp_strip.png"
        T.tick_strip(fr, sp["holds"], tmp, 0, 30, cols=15)
        rows.append(np.array(Image.open(tmp).convert("RGBA")))
        tmp.unlink()
    im = Image.fromarray(np.concatenate(rows, axis=0))
    ImageDraw.Draw(im).text((4, 4), "R51 (top 2 rows) / Run 50 (bottom 2 rows): n_tail ticks 0-29", fill=(255, 220, 120, 255))
    im.save(PROOF / "strip_n_tail_rise_on_above_main.png")
    print("-> proofs/r51/r/strip_n_tail_rise_on_above_main.png")


if __name__ == "__main__":
    main()

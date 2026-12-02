"""Run 46 lane A: write a shipped Rimefang clip (assets/bosses/rimefang_r46/<id>.png + <id>.json) from a cleaned strip and its timing.

The JSON is the contract RimefangClips reads (and F's reader duck-types):
  cell [w, h], frames n, holds [ticks per drawing], events {tell_end, strike_on, strike_off, recover_end} (frame indices),
  origin "feet": the body's feet line is row ground_y, its centre column anchor_x (facing right; mirror for left),
  sockets [per frame {back_anchor, mouth, eye, tail_root}: [x, y] cell px, facing right], every socket ON a body pixel,
  source (method, take, seed), tempo {first: [tell, strike, recover] ticks, learned: [...]}.

Sockets: from rig joints when the clip has a rig (v3 takes), else read off the silhouette (pixminimax takes):
  back_anchor = the top of the thick back (first run of >= 6 opaque pixels from the top) at 40 % of the body length from the tail end,
  2 px in; tail_root 33 %, 10 px in; mouth = the front-most body pixel's row band, 4 px back; eye 18 px back from the snout, 6 px under
  the head's top. Each is snapped to the nearest opaque pixel (the ride's anchor must sit on the drawn back).

  python tools/r46a/make_clip.py <strip.png> <id> --holds=3,3,.. --events=tell_end:12,strike_on:12,strike_off:18,recover_end:27 [--source=..]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "assets/bosses/rimefang_r46"
CELL = (256, 176)
GROUND_Y = 146
ANCHOR_X = 128


def _snap(m: np.ndarray, x: int, y: int) -> list[int]:
    h, w = m.shape
    x, y = int(np.clip(x, 0, w - 1)), int(np.clip(y, 0, h - 1))
    if m[y, x]:
        return [x, y]
    ys, xs = np.where(m)
    if not len(xs):
        return [x, y]
    i = int(((xs - x) ** 2 + (ys - y) ** 2).argmin())
    return [int(xs[i]), int(ys[i])]


def _thick_top(m: np.ndarray, x: int, run: int = 6) -> int:
    col = m[:, x]
    for y in range(len(col) - run):
        if col[y:y + run].all():
            return y
    ys = np.where(col)[0]
    return int(ys.min()) if len(ys) else m.shape[0] // 2


def sockets_from_silhouette(cell: np.ndarray) -> dict[str, list[int]]:
    m = cell[..., 3] > 0
    ys, xs = np.where(m)
    if not len(xs):
        return {k: [CELL[0] // 2, CELL[1] // 2] for k in ("back_anchor", "mouth", "eye", "tail_root")}
    left, right = int(xs.min()), int(xs.max())
    wd = right - left
    # the tail end is the left: the body proper starts where the silhouette gets tall
    colh = m.sum(0)
    body_cols = np.where(colh >= 24)[0]
    bl = int(body_cols.min()) if len(body_cols) else left
    bw = max(1, right - bl)
    xb = bl + int(0.40 * bw)
    back = _snap(m, xb, _thick_top(m, xb) + 2)
    xt = bl + int(0.12 * bw)
    tail = _snap(m, xt, _thick_top(m, xt) + 10)
    # snout: the front-most pixel inside the upper 70 % of the body rows
    top, bot = int(ys.min()), int(ys.max())
    band = m[top:top + int(0.7 * (bot - top + 1))]
    bys, bxs = np.where(band)
    fx = int(bxs.max())
    fy = int(np.median(bys[bxs >= fx - 2])) + top
    mouth = _snap(m, fx - 4, fy)
    ex = fx - 18
    eye = _snap(m, ex, _thick_top(m, max(0, ex), 4) + 6)
    return {"back_anchor": back, "mouth": mouth, "eye": eye, "tail_root": tail}


def write_clip(strip: Path | np.ndarray, cid: str, holds: list[int], events: dict[str, int], source: str, tempo: dict | None = None,
               sockets: list[dict] | None = None, kind: str = "motion") -> Path:
    im = np.array(Image.open(strip).convert("RGBA")) if isinstance(strip, Path) else strip
    n = im.shape[1] // CELL[0]
    cells = [im[:, i * CELL[0]:(i + 1) * CELL[0]] for i in range(n)]
    if len(holds) != n:
        raise SystemExit(f"{cid}: holds {len(holds)} != frames {n}")
    socks = sockets or [sockets_from_silhouette(c) for c in cells]
    meta = {"cell": list(CELL), "frames": n, "holds": holds, "events": events, "origin": "feet", "ground_y": GROUND_Y, "anchor_x": ANCHOR_X,
            "sockets": socks, "source": source, "kind": kind}
    if tempo:
        meta["tempo"] = tempo
    DEST.mkdir(parents=True, exist_ok=True)
    Image.fromarray(im).save(DEST / f"{cid}.png")
    (DEST / f"{cid}.json").write_text(json.dumps(meta, separators=(",", ":")))
    return DEST / f"{cid}.json"


if __name__ == "__main__":
    opts = dict(a[2:].split("=", 1) for a in sys.argv[3:] if a.startswith("--"))
    ev = {k: int(v) for k, v in (p.split(":") for p in opts["events"].split(","))}
    print(write_clip(Path(sys.argv[1]), sys.argv[2], [int(h) for h in opts["holds"].split(",")], ev, opts.get("source", "")))

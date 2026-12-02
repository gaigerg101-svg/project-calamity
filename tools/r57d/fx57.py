"""Run 57 lane D: the machine's two break effects, from the kept pick data/fx_picks.json row 65 ("Debris throw": explosions/dirt-explosion,
assets/approved/fx/finale_debris_throw) RECOLOURED OFFLINE to the machine's own ramp (the rule: pixelfx recoloured to the owner ramp; the
Run 24 precedent tools/r24/a_moment_fx.py), by value rank, alpha kept 0/255:
  * fx_shed.png  the whole burst (250 x 208 a frame, 11 frames): the armour blowing off (P3's line);
  * fx_break.png the same frames cut to a 96 x 96 window round the burst's heart with a round edge (radius 46): a part's break sized to the part
    (the lead 01:35: "big and lavender": now rust / olive / steel and the turret's size). Cropping only: never a scale.
Writes assets/bosses/wasteland/r57/fx_*.png and data/bosses/r57_boss_rig.json "fx".
python tools/r57d/fx57.py"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/approved/fx/finale_debris_throw"
A = ROOT / "assets/bosses/wasteland/r57"
DATA = ROOT / "data/bosses/r57_boss_rig.json"
# the machine's ramp, dark to light, sampled from its own hull drawing (ink rust, rust, olive, steel, the pale rim)
RAMP = [(66, 50, 44), (98, 70, 50), (126, 108, 78), (150, 142, 120), (176, 170, 150)]  # its top kept under white (the walk reads white dots as a dotted
# line); its bottom a dark rust, never near-black (the lead 02:41: a near-black cloud on the night sky reads as a hole)


def solid(a: np.ndarray) -> np.ndarray:
    """W 01:50 (the walk: "white dotted row" in the shed's blast): the pick's flat shock RING of single dots goes (pixels with <= 1 opaque 8-neighbour,
    twice; every piece under 14 px; the ground band outside the burst's foot, in main)."""
    out = a.copy()
    for _ in range(2):
        m = out[..., 3] > 0
        p = np.pad(m, 1)
        n8 = sum(np.roll(np.roll(p, dy, 0), dx, 1) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx)[1:-1, 1:-1]
        out[m & (n8 <= 1)] = 0
    # (the dither is KEPT: closing it into flat clumps failed the pixel-step check, r29: r1 0.25 / median run 5, "reads as upscaled";
    # with the ring gone and the ramp's top under white, the dithered smoke is not a white dotted line)
    # the floor ring's little hollow rounds in a row (and any speck): every piece under 14 px goes
    from scipy import ndimage
    lab, n = ndimage.label(out[..., 3] > 0, structure=np.ones((3, 3)))
    if n:
        sizes = ndimage.sum(np.ones(lab.shape), lab, index=np.arange(1, n + 1))
        small = np.isin(lab, np.nonzero(sizes < 14)[0] + 1)
        out[small] = 0
    return out


def recolour(a: np.ndarray) -> np.ndarray:
    out = a.copy()
    m = out[..., 3] > 0
    lum = out[..., :3].astype(np.float32) @ np.array([0.3, 0.59, 0.11], np.float32)
    vals = np.unique(lum[m])
    rank = {float(v): i for i, v in enumerate(vals)}
    n = max(1, len(vals) - 1)
    idx = np.zeros(lum.shape, np.int32)
    for v, i in rank.items():
        idx[(lum == v) & m] = int(round(i / n * (len(RAMP) - 1)))
    pal = np.array(RAMP, np.uint8)
    out[m, :3] = pal[idx[m]]
    out[..., 3] = np.where(m, 255, 0)
    return out


def main() -> None:
    meta = json.loads((SRC / "finale_debris_throw.json").read_text(encoding="utf-8"))
    sheet = np.array(Image.open(SRC / "finale_debris_throw.png").convert("RGBA"))
    frames = [f["frame"] for f in meta["frames"]]
    durs = [int(f.get("duration", 67)) for f in meta["frames"]]
    fw, fh = frames[0]["w"], frames[0]["h"]
    cells = [solid(recolour(sheet[f["y"]:f["y"] + fh, f["x"]:f["x"] + fw])) for f in frames]
    for c in cells:  # the pick's flat ground ring (a row of small rounds along its foot) goes whole: only the burst's own foot under its heart stays
        c[fh - 26:, : fw // 2 - 44] = 0
        c[fh - 26:, fw // 2 + 44:] = 0
    # the lead 05:25: the pick's FIRST frame is a small flat cream half-dome with a hard outline (32 x 22) that held 4 ticks under the belly at the
    # blast and read as an icon, not dust: the shed starts on frame 1 (the chunks). The heart and the break window still use every frame.
    shed = np.concatenate(cells[1:], axis=1)
    Image.fromarray(shed).save(A / "fx_shed.png")
    # the burst's heart: the opaque centroid over all frames
    acc = np.zeros((fh, fw), np.float32)
    for c in cells:
        acc += c[..., 3] > 0
    ys, xs = np.nonzero(acc)
    cy, cx = int(np.average(ys, weights=acc[ys, xs])), int(np.average(xs, weights=acc[ys, xs]))
    S, R = 96, 46
    yy, xx = np.mgrid[0:S, 0:S]
    disc = (xx - S / 2 + 0.5) ** 2 + (yy - S / 2 + 0.5) ** 2 <= R * R
    small = []
    for c in cells:
        pad = np.zeros((fh + S, fw + S, 4), np.uint8)
        pad[S // 2:S // 2 + fh, S // 2:S // 2 + fw] = c
        w = pad[cy:cy + S, cx:cx + S].copy()
        w[~disc] = 0
        small.append(w)
    Image.fromarray(np.concatenate(small, axis=1)).save(A / "fx_break.png")
    d = json.loads(DATA.read_text(encoding="utf-8"))
    d["sheets"]["fx_shed"] = "res://assets/bosses/wasteland/r57/fx_shed.png"
    d["sheets"]["fx_break"] = "res://assets/bosses/wasteland/r57/fx_break.png"
    d["fx"] = {"shed": {"cell": [fw, fh], "pivot": [cx, cy], "frames": len(cells) - 1, "ms": durs[1:]},
               "break": {"cell": [S, S], "pivot": [S // 2, S // 2], "frames": 6, "ms": durs[:6]},  # the chunks and the first puff: the later cloud fills the window
               "_about": "fx_picks row 65 (Debris throw: explosions/dirt-explosion) recoloured to the machine's ramp (tools/r57d/fx57.py)"}
    DATA.write_text(json.dumps(d, indent=1), encoding="utf-8", newline="\n")
    print("fx: shed", shed.shape, "break", (S, S * len(small)), "heart", (cx, cy))


if __name__ == "__main__":
    main()

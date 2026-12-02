"""Run 22 lane A (item 1, F2 BODY > R22 SOFTER STRIKES): the body jump INTO a smear / contact drawing (what Run 21 left alone), measured once offline.

Run 21 E's tools/r21/e_jumps.py, with the filter turned round: only the pairs whose FIRST drawing is a wind-up / anticipate / smear (not a follow / recover) and that jump >= MIN px,
written to data/anim/hero_pl/r22a_strike_jumps.json. The game starts the blow's drawing part of the way back (so the pop is at most CAP px) and melts the rest.

For each pair (a drawing -> the next drawing of a sword clip, and every movement / sword drawing -> a sword clip's first drawing) it lays
the two silhouettes on their feet (each clip's anchor) and finds the whole-body shift that best lays one on the other (most shared opaque
pixels, FFT cross-correlation, -14..14 px): an arm moving is (0, 0), a body that jumps is the jump. Pairs whose jump is >= MIN px go to
data/anim/hero_pl/r21e_jumps.json as "<from clip>:<i>><to clip>:<j>": [dx, dy] (facing right, + x = forward, + y = down). The game starts
the new drawing where the old body was and lets it slide home (HeroPLVisual._r21_smooth).

  python tools/r21/e_jumps.py
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "assets" / "approved" / "hero_pl"
DATA = ROOT / "data" / "anim" / "hero_pl"
OUT = DATA / "r22a_strike_jumps.json"
G = 192
AX, AY = 96, 140
MIN = 6
R = 14
R_WIDE = 26  # Run 21 looked only +-14 px: a stand into hit 1 is a 22 px jump (the audit saw 8 px left over)
FROM_LOCO = ["idle", "jump_rise", "apex", "jump_fall", "jump_land"]


# calibrated on the moves audit (tools/r22/a_moves_audit.tscn, proofs/r22/a/audit_v1.json), signed body move, + x forward, + y down:
LOCO = {"skid:0>skid:1": [-8, 0], "wall_jump:1>wall_jump:2": [13, -6]}  # a jump between two drawings of one movement clip (the Run 10 ease only handles a clip change)
GENERIC = {"*>dash:0": [7, 0], "*>dash_slash:0": [7, 0]}  # the ground dash's first drawing: U_run:4 -> dash:0 (7, 1). (dash_air: jump_rise:3 -> dash_air:0 is (6, -9) but a flat body over an upright one has no honest overlay: left)


def clip_cells(clip):
    js, png = DATA / f"{clip}.json", ART / f"{clip}.png"
    if not js.exists() or not png.exists():
        return []
    meta = json.loads(js.read_text(encoding="utf-8"))
    if "cell" not in meta or "anchor" not in meta:
        return []
    cw, ch = meta["cell"]
    ax, ay = meta["anchor"]
    im = np.array(Image.open(png).convert("RGBA"))
    n = im.shape[1] // cw
    out = []
    for i in range(n):
        m = im[:ch, i * cw:(i + 1) * cw, 3] == 255
        g = np.zeros((G, G), np.float32)
        y0, x0 = AY - ay, AX - ax
        ys, xs = np.where(m)
        ok = (ys + y0 >= 0) & (ys + y0 < G) & (xs + x0 >= 0) & (xs + x0 < G)
        g[ys[ok] + y0, xs[ok] + x0] = 1.0
        out.append(np.fft.rfft2(g) if m.any() else None)
    return out


def jump(fa, fb, R=R):
    """The shift that lays drawing b on drawing a = how far the body moved from a to b, negated."""
    c = np.fft.irfft2(fa * np.conj(fb), s=(G, G))
    best, bs = -1e9, (0, 0)
    for dy in range(-R, R + 1):
        for dx in range(-R, R + 1):
            v = c[dy % G, dx % G] - 0.02 * (abs(dx) + abs(dy))
            if v > best:
                best, bs = v, (dx, dy)
    return -bs[0], -bs[1]


def main():
    sword = sorted(p.stem for p in DATA.glob("sword_*.json") if not p.stem.endswith("_r20") and (ART / f"{p.stem}.png").exists())
    cells = {c: clip_cells(c) for c in sword + FROM_LOCO}
    table = {}
    for c in sword:
        cs = cells[c]
        names = [str(d.get("name", "")) for d in json.loads((DATA / f"{c}.json").read_text(encoding="utf-8")).get("drawings", [])]
        for i in range(1, len(cs)):
            if cs[i - 1] is None or cs[i] is None:
                continue
            if i - 1 >= len(names) or names[i - 1].startswith(("follow", "recover")):
                continue  # Run 21 E did the pairs after the blow; these are the wind-up -> smear -> contact lunges
            dx, dy = jump(cs[i - 1], cs[i])
            if max(abs(dx), abs(dy)) >= MIN:
                table[f"{c}:{i - 1}>{c}:{i}"] = [dx, dy]
    # entries: a swing's first drawing from a stand / jump / the last drawings of another swing, searched +-26 px: only those the Run 21 search capped (> 14 px)
    entries = {}
    for c in sword:
        cs = cells[c]
        if not cs or cs[0] is None:
            continue
        for src in FROM_LOCO + sword:
            if src == c:
                continue
            for k, f in enumerate(cells[src]):
                if f is None or (src not in FROM_LOCO and k < len(cells[src]) - 4):
                    continue
                dx, dy = jump(f, cs[0], R_WIDE)
                if max(abs(dx), abs(dy)) > R:  # the Run 21 search (+-14) was capped here
                    entries[f"{src}:{k}>{c}:0"] = [dx, dy]
    print("R22A entries (> 14 px, +-26 search): %d" % len(entries))
    old = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() else {}
    OUT.write_text(json.dumps({"about": "Run 22 A: tools/r22/a_jumps.py (strikes: the body jump into a smear / contact drawing, px, facing right, + x forward, + y down) and "
                               "tools/r22/a_calibrate.py (entries: a pair laid exactly, calibrated on the moves audit)", "min": MIN,
                               "strikes": table, "entries": entries, "loco": LOCO, "generic": GENERIC}, indent=0, sort_keys=True), encoding="utf-8")
    inner = {k: v for k, v in table.items() if k.split(">")[0].split(":")[0] == k.split(">")[1].split(":")[0]}
    print("R22A strike jumps: %d pairs >= %d px (%d inside a clip) -> %s" % (len(table), MIN, len(inner), OUT))
    for k, v in sorted(inner.items(), key=lambda kv: -max(abs(kv[1][0]), abs(kv[1][1])))[:12]:
        print("  ", k, v)


if __name__ == "__main__":
    main()

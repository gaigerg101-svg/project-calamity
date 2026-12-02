"""Run 21 lane E (item 1): the body jump between two sword drawings, measured once offline, for F2 BODY > R21 SMOOTHER MOVES.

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
OUT = DATA / "r21e_jumps.json"
G = 192
AX, AY = 96, 140
MIN = 5
R = 14
FROM_LOCO = ["idle", "jump_rise", "apex", "jump_fall", "jump_land"]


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


def jump(fa, fb):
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
            if i - 1 >= len(names) or not names[i - 1].startswith(("follow", "recover")):
                continue  # only after the blow: a wind-up / smear / contact drawing is where the blade and its arc are
            dx, dy = jump(cs[i - 1], cs[i])
            if max(abs(dx), abs(dy)) >= MIN:
                table[f"{c}:{i - 1}>{c}:{i}"] = [dx, dy]
        if not cs or cs[0] is None:
            continue
        for src in FROM_LOCO + sword:
            if src == c:
                continue
            for k, f in enumerate(cells[src]):
                if f is None or (src not in FROM_LOCO and k < len(cells[src]) - 4):  # a chain starts from the last drawings of a swing
                    continue
                dx, dy = jump(f, cs[0])
                if max(abs(dx), abs(dy)) >= MIN:
                    table[f"{src}:{k}>{c}:0"] = [dx, dy]
    OUT.write_text(json.dumps({"about": "Run 21 E: tools/r21/e_jumps.py (body jump between two sword drawings, px, facing right)", "min": MIN,
                               "jumps": table}, indent=0, sort_keys=True), encoding="utf-8")
    inner = {k: v for k, v in table.items() if k.split(">")[0].split(":")[0] == k.split(">")[1].split(":")[0]}
    print("R21E jumps: %d pairs >= %d px (%d inside a clip) -> %s" % (len(table), MIN, len(inner), OUT))
    for k, v in sorted(inner.items(), key=lambda kv: -max(abs(kv[1][0]), abs(kv[1][1])))[:12]:
        print("  ", k, v)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Run 09 A4: stills of the weapon tier looks (data/weapon_looks.json) at tiers 1 / 4 / 6 / 8, colour and greyscale, plus the particle pick sheet.
The recolour + 1 px rim here is the same rule as game/combat/weapon_tier.gdshader (exact colour swap; a transparent pixel with an opaque
4-neighbour becomes the glow colour). Measures: off-palette px, rim px outside the 1 px band, greyscale difference between the 4 tiers.

    python -I tools/pixellab/weapon_tier_sheet.py [--pick]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "wip" / "ranger_r9" / "tiers"
LOOKS = json.loads((ROOT / "data" / "weapon_looks.json").read_text(encoding="utf-8"))
PICKS = ROOT / "assets" / "wip" / "fx" / "r9a_tier_particle"
K = 3
BG = (46, 33, 77, 255)


def hexrgb(h: str) -> tuple[int, int, int]:
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def palette_set() -> set[tuple[int, int, int]]:
    pal = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))
    out: set = set()
    def walk(v: object) -> None:
        if isinstance(v, str) and v.startswith("#") and len(v) == 7:
            out.add(hexrgb(v.lower()))
        elif isinstance(v, (dict, list)):
            for x in (v.values() if isinstance(v, dict) else v):
                walk(x)
    walk(pal.get("master")); walk(pal.get("extended")); walk(pal.get("ramps"))
    return out


def cell(sheet: Path, k: int, size: int = 96) -> np.ndarray:
    a = np.array(Image.open(sheet).convert("RGBA"))
    r, c = divmod(k, a.shape[1] // size)
    return a[r * size:(r + 1) * size, c * size:(c + 1) * size].copy()


def tier_look(img: np.ndarray, weapon: str, tier: int) -> tuple[np.ndarray, int]:
    src = [hexrgb(h) for h in LOOKS[weapon]["from"]]
    row = LOOKS[weapon]["tiers"][str(tier)]
    to = [hexrgb(h) for h in row["to"]]
    out = img.copy()
    op = img[..., 3] == 255
    for s, t in zip(src, to):
        m = op & (img[..., :3] == np.array(s)).all(axis=2)
        out[m, :3] = t
    rim = 0
    if row["glow"]:
        n = np.zeros(op.shape, bool)
        n[1:, :] |= op[:-1, :]; n[:-1, :] |= op[1:, :]; n[:, 1:] |= op[:, :-1]; n[:, :-1] |= op[:, 1:]
        ring = n & ~op
        out[ring] = (*hexrgb(row["glow"]), 255)
        rim = int(ring.sum())
    return out, rim


def particle(name: str, frame: int = 6) -> np.ndarray:
    p = PICKS / name / f"{name}.png"
    meta = json.loads((PICKS / name / f"{name}.json").read_text(encoding="utf-8"))
    fr = list(meta["frames"].values())[min(frame, len(meta["frames"]) - 1)]["frame"] if isinstance(meta["frames"], dict) else meta["frames"][min(frame, len(meta["frames"]) - 1)]["frame"]
    a = np.array(Image.open(p).convert("RGBA"))
    return a[fr["y"]:fr["y"] + fr["h"], fr["x"]:fr["x"] + fr["w"]]


def over(base: np.ndarray, top: np.ndarray, x: int, y: int, behind: bool = True) -> np.ndarray:
    out = base.copy()
    for (yy, xx) in zip(*np.nonzero(top[..., 3] == 255)):
        X, Y = x + xx, y + yy
        if 0 <= X < out.shape[1] and 0 <= Y < out.shape[0] and (not behind or out[Y, X, 3] == 0):
            out[Y, X] = top[yy, xx]
    return out


def up(a: np.ndarray) -> Image.Image:
    bg = Image.new("RGBA", (a.shape[1], a.shape[0]), BG)
    bg.alpha_composite(Image.fromarray(a, "RGBA"))
    return bg.resize((a.shape[1] * K, a.shape[0] * K), Image.NEAREST)


def font() -> ImageFont.ImageFont:
    try:
        return ImageFont.truetype("arial.ttf", 14)
    except OSError:
        return ImageFont.load_default()


def weapons() -> dict[str, np.ndarray]:
    hp = ROOT / "assets" / "approved" / "hero_pl"
    sword = cell(hp / "sword" / "sword_t1.png", 0)
    bow = cell(hp / "bow" / "bow_d16.png", 0)
    arrow = cell(hp / "bow" / "arrow.png", 0)
    bow = over(bow, np.roll(arrow, -16, axis=1), 0, 0, behind=False)  # the nocked arrow, nock 16 px behind the grip
    bolt = np.zeros((96, 96, 4), np.uint8)
    fx = ROOT / "assets" / "approved" / "fx" / "arcanum_laser"
    if (fx / "arcanum_laser.png").exists():
        meta = json.loads((fx / "arcanum_laser.json").read_text(encoding="utf-8"))
        frames = meta["frames"] if isinstance(meta["frames"], list) else list(meta["frames"].values())
        fr = frames[len(frames) // 2]["frame"]
        b = np.array(Image.open(fx / "arcanum_laser.png").convert("RGBA"))[fr["y"]:fr["y"] + fr["h"], fr["x"]:fr["x"] + fr["w"]]
        b = b[: min(b.shape[0], 92), : min(b.shape[1], 92)]
        bolt = over(bolt, b, (96 - b.shape[1]) // 2, (96 - b.shape[0]) // 2, behind=False)
    return {"ferrum": sword, "sagitta": bow, "arcanum": bolt}


def crop(a: np.ndarray) -> np.ndarray:
    ys, xs = np.nonzero(a[..., 3] == 255)
    if len(xs) == 0:
        return a
    return a[max(0, ys.min() - 6):ys.max() + 7, max(0, xs.min() - 10):xs.max() + 11]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    pal = palette_set()
    pick = json.loads((ROOT / "data" / "fx_picks.json").read_text(encoding="utf-8"))
    prow = next((r for r in pick["picks"] if r.get("event") == "weapon tier particle"), None)
    pname = ("tierp_" + prow["effect"].split("/")[-1].replace("-", "_")) if prow else None
    ws = weapons()
    report = {}
    f = font()
    if "--pick" in sys.argv:
        cands = sorted(p.name for p in PICKS.iterdir() if p.is_dir())
        rows = []
        for w in ("ferrum", "sagitta"):
            base, _ = tier_look(ws[w], w, 6)
            for c in cands:
                rows.append((f"{w} t6 + {c}", crop(over(base, particle(c), 30, 26))))
        W = sum(up(a).width + 10 for _, a in rows) + 10
        H = max(up(a).height for _, a in rows) + 40
        sh = Image.new("RGBA", (W, H), (18, 16, 26, 255)); d = ImageDraw.Draw(sh); x = 10
        for lab, a in rows:
            im = up(a); sh.paste(im, (x, 10)); d.text((x, 14 + im.height), lab, fill=(230, 230, 240, 255), font=f); x += im.width + 10
        sh.save(OUT / "particle_pick.png")
        print("wrote", OUT / "particle_pick.png")
        return 0
    for w, img in ws.items():
        cells = []
        greys = []
        for t in (1, 4, 6, 8):
            a, rim = tier_look(img, w, t)
            if t >= 6 and pname and (PICKS / pname).exists():
                a = over(a, particle(pname, 4 if t == 6 else 9), 34, 24)
            a = crop(a)
            op = a[..., 3] == 255
            off = int(sum(1 for c in map(tuple, a[op][:, :3]) if c not in pal))
            g = np.array(Image.fromarray(a, "RGBA").convert("LA"))
            cells.append((f"{w} tier {t}" + (f" rim {rim}" if rim else ""), a))
            greys.append(g)
            report[f"{w}_t{t}"] = {"off_palette": off, "rim_px": rim}
        # greyscale difference: mean |L| difference between tiers on the union silhouette (pairs)
        diffs = {}
        for i, ti in enumerate((1, 4, 6, 8)):
            for j, tj in enumerate((1, 4, 6, 8)):
                if j <= i:
                    continue
                gi, gj = greys[i], greys[j]
                h, wd = min(gi.shape[0], gj.shape[0]), min(gi.shape[1], gj.shape[1])
                gi, gj = gi[:h, :wd], gj[:h, :wd]
                m = (gi[..., 1] > 0) | (gj[..., 1] > 0)
                diffs[f"{ti}-{tj}"] = round(float(np.abs(gi[..., 0].astype(int) - gj[..., 0].astype(int))[m].mean()), 1)
        report[f"{w}_grey_diff"] = diffs
        for mode in ("colour", "grey"):
            ims = []
            for lab, a in cells:
                im = up(a)
                if mode == "grey":
                    im = im.convert("L").convert("RGBA")
                ims.append((lab, im))
            W = sum(im.width + 10 for _, im in ims) + 10
            H = max(im.height for _, im in ims) + 40
            sh = Image.new("RGBA", (W, H), (18, 16, 26, 255)); d = ImageDraw.Draw(sh); x = 10
            for lab, im in ims:
                sh.paste(im, (x, 10)); d.text((x, 14 + im.height), lab, fill=(230, 230, 240, 255), font=f); x += im.width + 10
            sh.save(OUT / f"{w}_tiers_{mode}.png")
    (OUT / "tier_measures.json").write_text(json.dumps(report, indent=1), encoding="utf-8")
    print(json.dumps(report, indent=1))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

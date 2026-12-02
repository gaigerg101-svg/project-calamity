"""Run 45 lane M: the enemy audit. For every Forest + Snow (+ Wasteland) enemy sheet: clips, drawings, ticks per drawing, the data's tell/active/recover ticks,
the visible size at 1x against the 48 px hero, and a 3x contact sheet + a colour-removed silhouette sheet per enemy.

python tools/r45m/audit.py [--out proofs/r45/m/audit] [--only snow_stump,...]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
HERO_H = 48

# sheet dir -> (enemy id, data json)
def entries() -> list[tuple[str, Path, Path]]:
    out: list[tuple[str, Path, Path]] = []
    for sub in sorted((ROOT / "assets/enemies/forest").iterdir()):
        j = sub / f"{sub.name}.json"
        if j.exists():
            out.append((f"forest_{sub.name}", j, ROOT / f"game/enemies/forest/forest_{sub.name}.json"))
    for sub in sorted((ROOT / "assets/enemies/snow").iterdir()):
        j = sub / f"{sub.name}.json"
        if j.exists():
            out.append((f"snow_{sub.name}", j, ROOT / f"data/enemies/snow_{sub.name}.json"))
    for sub in sorted((ROOT / "assets/enemies").iterdir()):
        if sub.is_dir() and sub.name not in ("forest", "snow"):
            j = sub / f"{sub.name}.json"
            if j.exists():
                out.append((sub.name, j, ROOT / f"data/enemies/{sub.name}.json"))
    return out


def bbox_of(im: Image.Image) -> tuple[int, int, int, int] | None:
    return im.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox()


def diff_frac(a: Image.Image, b: Image.Image) -> float:
    pa, pb = a.load(), b.load()
    n = 0
    tot = 0
    for y in range(a.height):
        for x in range(a.width):
            ca, cb = pa[x, y], pb[x, y]
            if ca[3] > 127 or cb[3] > 127:
                tot += 1
                if ca != cb:
                    n += 1
    return n / tot if tot else 0.0


def main(argv: list[str]) -> None:
    out_dir = ROOT / "proofs/r45/m/audit"
    only: set[str] = set()
    i = 0
    while i < len(argv):
        if argv[i] == "--out":
            out_dir = Path(argv[i + 1]); i += 2; continue
        if argv[i] == "--only":
            only = set(argv[i + 1].split(",")); i += 2; continue
        i += 1
    out_dir.mkdir(parents=True, exist_ok=True)
    rows: list[dict] = []
    for eid, sj, dj in entries():
        if only and eid not in only:
            continue
        meta = json.loads(sj.read_text(encoding="utf-8"))
        data = json.loads(dj.read_text(encoding="utf-8")) if dj.exists() else {}
        sheet = Image.open(sj.with_suffix(".png")).convert("RGBA")
        cw, ch = meta["cell"]
        anchor = meta.get("anchor", [cw // 2, ch])
        clips = meta["clips"]
        scale = 3
        maxn = max(int(c["frames"]) for c in clips.values())
        lab = 70
        W = lab + maxn * cw * scale
        H = len(clips) * ch * scale
        sheet_img = Image.new("RGBA", (W, H), (38, 36, 54, 255))
        sil_img = Image.new("RGBA", (W, H), (200, 200, 210, 255))
        d1 = ImageDraw.Draw(sheet_img)
        d2 = ImageDraw.Draw(sil_img)
        rec: dict = {"id": eid, "cell": [cw, ch], "anchor": anchor, "clips": {}, "attacks": {}}
        allb = [10**6, 10**6, -1, -1]
        for r, (cname, cd) in enumerate(clips.items()):
            n = int(cd["frames"])
            row = int(cd["row"])
            frs = [sheet.crop((k * cw, row * ch, (k + 1) * cw, (row + 1) * ch)) for k in range(n)]
            diffs = [diff_frac(frs[k], frs[k + 1]) for k in range(n - 1)]
            bbs = [bbox_of(f) for f in frs]
            valid = [b for b in bbs if b]
            if valid:
                bw = max(b[2] - b[0] for b in valid)
                bh = max(b[3] - b[1] for b in valid)
            else:
                bw = bh = 0
            for b in valid:
                allb = [min(allb[0], b[0]), min(allb[1], b[1]), max(allb[2], b[2]), max(allb[3], b[3])]
            rec["clips"][cname] = {"frames": n, "fps": int(cd["fps"]), "loop": bool(cd.get("loop", True)), "ticks_per_drawing": round(60.0 / max(1, int(cd["fps"])), 1),
                                   "min_diff_pct": round(100 * min(diffs), 1) if diffs else None, "bbox_wh": [bw, bh]}
            d1.text((4, r * ch * scale + 4), f"{cname} {n}f@{cd['fps']}", fill=(230, 230, 230, 255))
            d2.text((4, r * ch * scale + 4), f"{cname}", fill=(30, 30, 30, 255))
            for k, f in enumerate(frs):
                x0 = lab + k * cw * scale
                y0 = r * ch * scale
                big = f.resize((cw * scale, ch * scale), Image.NEAREST)
                d1.rectangle([x0, y0, x0 + cw * scale - 1, y0 + ch * scale - 1], outline=(60, 58, 80, 255))
                d2.rectangle([x0, y0, x0 + cw * scale - 1, y0 + ch * scale - 1], outline=(170, 170, 180, 255))
                sheet_img.alpha_composite(big, (x0, y0))
                sil = Image.new("RGBA", big.size, (20, 20, 28, 255))
                m = big.getchannel("A").point(lambda v: 255 if v > 127 else 0)
                sil_img.paste(sil, (x0, y0), m)
                d1.text((x0 + 3, y0 + ch * scale - 12), str(k), fill=(150, 150, 170, 255))
        sheet_img.save(out_dir / f"{eid}_3x.png")
        sil_img.save(out_dir / f"{eid}_sil_3x.png")
        for aid, ad in (data.get("attacks", {}) or {}).items():
            rec["attacks"][aid] = {k: ad.get(k) for k in ("tell_f", "active_f", "recover_f", "damage", "tell", "clip_tell", "clip_attack", "clip_recover")}
        rec["size_visible"] = [allb[2] - allb[0], allb[3] - allb[1]] if allb[2] >= 0 else [0, 0]
        rec["body"] = data.get("body")
        rec["hp"] = data.get("hp")
        rec["ichor_drop"] = data.get("ichor_drop")
        rec["verb"] = data.get("verb")
        rows.append(rec)
        # 1x beside the hero (a 48 px bar)
        hs = Image.new("RGBA", (cw + 60, max(ch, HERO_H) + 4), (38, 36, 54, 255))
        hd = ImageDraw.Draw(hs)
        hd.rectangle([6, hs.height - 2 - HERO_H, 6 + 20, hs.height - 2], fill=(90, 120, 200, 255))
        hd.text((8, hs.height - HERO_H), "hero", fill=(255, 255, 255, 255))
        base = sheet.crop((0, int(clips.get("idle", {"row": 0})["row"]) * ch, cw, (int(clips.get("idle", {"row": 0})["row"]) + 1) * ch))
        hs.alpha_composite(base, (40, hs.height - 2 - ch))
        hs.save(out_dir / f"{eid}_vs_hero_1x.png")
    (out_dir / "audit.json").write_text(json.dumps(rows, indent=1), encoding="utf-8")
    for r in rows:
        print(f"== {r['id']} cell {r['cell']} visible {r['size_visible']} body {r['body']} hp {r['hp']} ichor {r['ichor_drop']}")
        for cn, c in r["clips"].items():
            print(f"   clip {cn:10s} {c['frames']}f @{c['fps']} ({c['ticks_per_drawing']} t/draw) loop={c['loop']} min_diff={c['min_diff_pct']}% bbox={c['bbox_wh']}")
        for an, a in r["attacks"].items():
            print(f"   attack {an}: {a}")


if __name__ == "__main__":
    main(sys.argv[1:])

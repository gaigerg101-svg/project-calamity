"""Run 55 lane A: an OFFLINE per-tick strip of one attack, the clip that ships today (by its fps, as EnemyArt.frame_at plays it; a one-shot holds its
last drawing) above the R55 clips (by their raw holds), every tick one cell at 1x (+ 3x), aligned on each sheet's anchor.
python tools/r55a/sheet_strip.py <kind> <attack>     kinds: kite, grenadier, mule, trooper (the attack's data ticks from data/enemies/<id>.json)"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
KINDS = {"kite": ("wl_kite", "assets/enemies/wl_kite/wl_kite"), "grenadier": ("wl_grenadier", "assets/enemies/wl_grenadier_r43/wl_grenadier_r43"),
         "mule": ("wl_mule", "assets/enemies/wl_mule_r43/wl_mule_r43"), "trooper": ("wl_trooper", "assets/enemies/wl_trooper_r43/wl_trooper_r43"),
         "ox": ("ox_carrier", "assets/enemies/ox_carrier/ox_carrier"), "miner": ("gullet_miner", "assets/enemies/gullet_miner/gullet_miner"),
         "lancer": ("thrall_lancer", "assets/enemies/thrall_lancer/thrall_lancer"), "acolyte": ("hollow_acolyte", "assets/enemies/hollow_acolyte/hollow_acolyte"),
         "moth": ("mote_moth", "assets/enemies/mote_moth/mote_moth")}


def cells(png: Path, js: dict, name: str) -> tuple[list[Image.Image], dict]:
    cw, ch = js["cell"]
    cd = js["clips"][name]
    sh = Image.open(png).convert("RGBA")
    return [sh.crop((i * cw, cd["row"] * ch, (i + 1) * cw, (cd["row"] + 1) * ch)) for i in range(cd["frames"])], cd


def old_seq(base: Path, clip: str, ticks: int, t0: int = 0) -> tuple[list[Image.Image], tuple[int, int]]:
    js = json.loads(base.with_suffix(".json").read_text(encoding="utf-8"))
    ims, cd = cells(base.with_suffix(".png"), js, clip)
    out = []
    for t in range(t0, t0 + ticks):  # the same clip in the next state keeps playing (IchorEnemy._show resets clip_t only on a new clip)
        i = (t * int(cd["fps"])) // 60
        out.append(ims[i % len(ims)] if cd.get("loop", True) else ims[min(i, len(ims) - 1)])
    return out, tuple(js["anchor"])


def new_seq(base: Path, clip: str, ticks: int) -> tuple[list[Image.Image], tuple[int, int]]:
    p = Path(str(base) + "_r55.json")
    js = json.loads(p.read_text(encoding="utf-8"))
    ims, cd = cells(p.with_suffix(".png"), js, clip)
    holds = cd["holds"]
    lf = int(cd.get("loop_from", -1))
    seq = []
    for i, h in enumerate(holds):
        seq += [i] * int(h)
    while len(seq) < ticks:
        if lf >= 0:
            for i in range(lf, len(holds)):
                seq += [i] * int(holds[i])
        else:
            seq.append(len(holds) - 1)
    return [ims[i] for i in seq[:ticks]], tuple(js["anchor"])


def main() -> None:
    kind, attack = sys.argv[1], sys.argv[2]
    eid, rel = KINDS[kind]
    base = ROOT / rel
    data = json.loads((ROOT / f"data/enemies/{eid}.json").read_text(encoding="utf-8"))
    a = data["attacks"][attack]
    rows = []
    old_ims, old_anc, new_ims, new_anc = [], None, [], None
    prev, t0 = "", 0
    for st, key, ck in (("tell", "tell_f", "clip_tell"), ("attack", "active_f", "clip_attack"), ("recover", "recover_f", "clip_recover")):
        n = int(a[key])
        oc = a.get(ck) or "idle"
        t0 = t0 if oc == prev else 0
        o, old_anc = old_seq(base, oc, n, t0)
        prev, t0 = oc, t0 + n
        nw, new_anc = new_seq(base, f"{attack}_{st}_r55", n)
        old_ims += o
        new_ims += nw
    rows = [("today", old_ims, old_anc), ("R55", new_ims, new_anc)]
    left = max(r[2][0] for r in rows)
    right = max(im.width - r[2][0] for r in rows for im in r[1])
    top = max(r[2][1] for r in rows)
    bot = max(im.height - r[2][1] for r in rows for im in r[1])
    for scale, wrap, suffix in ((1, 34, ""), (3, 17, "_3x")):
        cw, chh = (left + right) * scale, (top + bot) * scale
        lines = sum((len(r[1]) + wrap - 1) // wrap for r in rows)
        img = Image.new("RGB", (50 + wrap * (cw + 1), lines * (chh + 10) + 8), (34, 36, 50))
        dr = ImageDraw.Draw(img)
        y = 0
        for label, ims, anc in rows:
            prev = None
            for k in range(0, len(ims), wrap):
                if k == 0:
                    dr.text((2, y + 2), label, fill=(255, 255, 255))
                for j, im in enumerate(ims[k:k + wrap]):
                    c = im.resize((im.width * scale, im.height * scale), Image.NEAREST) if scale != 1 else im
                    x = 50 + j * (cw + 1)
                    img.paste(c, (x + (left - anc[0]) * scale, y + (top - anc[1]) * scale), c)
                    if im is not prev:
                        dr.text((x + 1, y + chh), str(k + j), fill=(230, 200, 120))
                    prev = im
                y += chh + 10
            y += 4
        out = ROOT / "proofs/r55/a" / f"a_{kind}_{attack}_sheet{suffix}.png"
        img.save(out)
        print("wrote", out, img.size)


if __name__ == "__main__":
    main()

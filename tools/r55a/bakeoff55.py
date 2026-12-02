"""Run 55 lane A: the bake-off (ANSWERS 3; docs/goal55/ANIM_BAKEOFF.md). Two subjects, one attack each, four methods, per tick at 1x beside the clip
that ships today, the still-part number (still55: a part whose transform did not change keeps identical pixels) and a boil number (the median share of
changed pixels between neighbouring drawings after the best whole-frame shift, tools/r49r/still_parts.boil's measure).
python tools/r55a/bakeoff55.py trooper|ram
Writes proofs/r55/a/bakeoff/<subject>_ticks_1x.png (+ _3x), <subject>_numbers.json."""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
for d in ("tools/r45m", "tools/r52e", "tools/r54e"):
    sys.path.insert(0, str(ROOT / d))
sys.path.insert(0, str(HERE))
import clipkit as ck  # noqa: E402
import still55  # noqa: E402

OUT = ROOT / "proofs/r55/a/bakeoff"
BATCH = ROOT / "proofs/r55/a/batches"


def boil(frames: list[Image.Image]) -> float:
    vals = []
    for x, y in zip(frames, frames[1:]):
        a, b = np.array(x.convert("RGBA")), np.array(y.convert("RGBA"))
        best = 1.0
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                bb = np.roll(np.roll(b, dy, 0), dx, 1)
                both = (a[..., 3] > 0) & (bb[..., 3] > 0)
                if both.sum() < 60:
                    continue
                ch = (np.abs(a[..., :3].astype(int) - bb[..., :3].astype(int)).sum(-1) > 0) & both
                best = min(best, ch.sum() / both.sum())
        vals.append(best)
    return float(np.median(vals)) if vals else 0.0


def per_tick(rows: list[tuple[str, list[Image.Image]]], anchor: tuple[int, int], out: Path, scale: int, wrap: int, crop: tuple[int, int, int, int]) -> None:
    """rows = (label, one image per tick); every image is a full cell with the same anchor; `crop` = the cell box shown (x0, y0, x1, y1)."""
    cw, chh = (crop[2] - crop[0]) * scale, (crop[3] - crop[1]) * scale
    lab = 10
    n_lines = sum((len(s) + wrap - 1) // wrap for _, s in rows)
    W = 96 + wrap * (cw + 1)
    H = n_lines * (chh + lab + 1) + 8 * len(rows)
    img = Image.new("RGB", (W, H), (28, 30, 44))
    dr = ImageDraw.Draw(img)
    y = 0
    for label, seq in rows:
        prev = None
        for k in range(0, len(seq), wrap):
            if k == 0:
                dr.text((2, y + 2), label, fill=(255, 255, 255))
            for j, im in enumerate(seq[k:k + wrap]):
                c = im.crop(crop)
                if scale != 1:
                    c = c.resize((c.width * scale, c.height * scale), Image.NEAREST)
                x = 96 + j * (cw + 1)
                img.paste(c, (x, y), c)
                new = prev is None or im is not prev
                dr.text((x + 1, y + chh), f"{k + j}" if new else ".", fill=(230, 200, 120) if new else (110, 110, 120))
                prev = im
            y += chh + lab + 1
        y += 8
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print("wrote", out, img.size)


def expand(ims: list[Image.Image], holds: list[int]) -> list[Image.Image]:
    s: list[Image.Image] = []
    for im, h in zip(ims, holds):
        s += [im] * h
    return s


def trooper() -> dict:
    import trooper55 as t
    t.ensure_src()
    ck.use_source_colours(t.SRC)
    nums: dict[str, dict] = {}
    today = t.today_as_played()
    nums["today (R43 sheet as played)"] = {"generations": 0, "still": "n/a (no rig: one PixelLab clip)", "boil": round(boil([today[0]] + [today[i] for i in range(1, len(today)) if today[i] is not today[i - 1]]), 3)}
    # (i)
    a = t.bake_clip(t.TELL, None, "tell"), t.bake_clip(t.STRIKE, None, "strike"), t.bake_clip(t.RECOVER, None, "recover")
    i_ims = a[0][0] + a[1][0] + a[2][0]
    st = still55.still(i_ims, a[0][1] + a[1][1] + a[2][1], a[0][2] + a[1][2] + a[2][2], [p["name"] for p in t.PARTS])
    nums["(i) rig on its own drawing"] = {"generations": 0, "still": st, "boil": round(boil(i_ims), 3)}
    seq_i = expand(a[0][0], t.TELL_H) + expand(a[1][0], t.STRIKE_H) + expand(a[2][0], t.RECOVER_H)
    # (ii)
    P = t.parts_ii()
    b = t.bake_clip(t.TELL_II, P, "ii_tell"), t.bake_clip(t.STRIKE_II, P, "ii_strike"), t.bake_clip(t.RECOVER_II, P, "ii_rec")
    ii_ims = b[0][0] + b[1][0] + b[2][0]
    st2 = still55.still(ii_ims, b[0][1] + b[1][1] + b[2][1], b[0][2] + b[1][2] + b[2][2], [p["name"] for p in P])
    nums["(ii) + drawn shins (batch 09)"] = {"generations": 5, "still": st2, "boil": round(boil(ii_ims), 3)}
    seq_ii = expand(b[0][0], t.TELL_H) + expand(b[1][0], t.STRIKE_H) + expand(b[2][0], t.RECOVER_H)
    rows = [("today R43", today), ("(i) rig", seq_i), ("(ii) +parts", seq_ii)]
    # (iii): the drawn extreme over (ii)'s strike drawing 1 (its 3 ticks)
    ex = BATCH / "11_trooper_extreme" / "cand_00.png"
    if ex.exists():
        e = Image.open(ex).convert("RGBA").crop((0, 0, t.CELL[0], t.CELL[1]))
        e = t.smear(ck.snap(e), None, 2)
        s_ims = list(b[1][0])
        s_ims[1] = e
        iii_ims = b[0][0] + s_ims + b[2][0]
        st3 = still55.still(iii_ims, b[0][1] + b[1][1] + b[2][1], b[0][2] + b[1][2] + b[2][2], [p["name"] for p in P])
        nums["(iii) (ii) + a drawn extreme (batch 11)"] = {"generations": 10, "still": st3, "boil": round(boil(iii_ims), 3)}
        rows.append(("(iii) +extreme", expand(b[0][0], t.TELL_H) + expand(s_ims, t.STRIKE_H) + expand(b[2][0], t.RECOVER_H)))
    # (iv): skeleton takes on the 14 key poses
    for take in (1, 2, 3):
        d = BATCH / f"04_trooper_skel_take{take}"
        if not (d / "cand_13.png").exists():
            continue
        sk = [ck.snap(Image.open(d / f"cand_{i:02d}.png").convert("RGBA")) for i in range(14)]
        kres = __import__("bake55").bake(t.rig(t.KEY14), None)
        st4 = still55.still(sk, [o for _, o, _ in kres], [k for _, _, k in kres], [p["name"] for p in t.PARTS])
        nums[f"(iv) skeleton take {take}"] = {"generations": 3, "still": st4, "boil": round(boil(sk), 3)}
        idle = Image.open(t.SRC).convert("RGBA")
        rec = [sk[9], sk[10], sk[9], sk[10], sk[9], sk[11], sk[12], sk[13], sk[13], idle]
        rows.append((f"(iv) skel {take}", expand(sk[0:7], t.TELL_H) + expand(sk[7:10], t.STRIKE_H) + expand(rec, t.RECOVER_H)))
    per_tick(rows, t.ANCHOR, OUT / "trooper_ticks_1x.png", 1, 51, (18, 28, 84, 68))
    per_tick(rows, t.ANCHOR, OUT / "trooper_ticks_3x.png", 3, 17, (18, 28, 84, 68))
    # the strike alone (tell's last 6 ticks, the 12 strike ticks, the first 12 of the recovery) at 3x: where the methods differ most
    per_tick([(lab, s[30:60]) for lab, s in rows], t.ANCHOR, OUT / "trooper_strike_3x.png", 3, 15, (18, 28, 84, 68))
    (OUT / "trooper_numbers.json").write_text(json.dumps(nums, indent=1), encoding="utf-8", newline="\n")
    return nums


def ram() -> dict:
    import ram55 as r
    nums: dict[str, dict] = {}
    o = r.bake_all()
    order = ("charge_tell", "charge_strike", "charge_recover")
    ims = sum((o[n][0] for n in order), [])
    st = still55.still(ims, sum((o[n][1] for n in order), []), sum((o[n][2] for n in order), []), o["charge_tell"][4])
    nums["(i) = today (R52 rig tell / recover + R54 rig gallop)"] = {"generations": 0, "still": st, "boil": round(boil(ims), 3)}

    def played(clips: dict) -> list[Image.Image]:
        t_ims, t_h = clips["charge_tell"]
        s_ims, s_h = clips["charge_strike"]
        r_ims, r_h = clips["charge_recover"]
        seq = expand(t_ims, t_h)
        while len(seq) < 40 + 56:
            for im, h in zip(s_ims, s_h):
                seq += [im] * h
        seq = seq[:96]
        rec = expand(r_ims, r_h)
        tail = expand(r_ims[5:], r_h[5:])
        while len(rec) < 70:
            rec += tail
        return seq + rec[:70]
    base = {n: (o[n][0], o[n][3]) for n in order}
    rows = [("today = (i)", played(base))]
    o2 = r.bake_ii()
    ii_ims = sum((o2[n][0] for n in order), [])
    st2 = still55.still(ii_ims, sum((o2[n][1] for n in order), []), sum((o2[n][2] for n in order), []), o2["charge_tell"][4])
    nums["(ii) + drawn near legs (batch 10, mapped to its ramp)"] = {"generations": 6, "still": st2, "boil": round(boil(ii_ims), 3)}
    rows.append(("(ii) +parts", played({n: (o2[n][0], o2[n][3]) for n in order})))
    ex = BATCH / "12_ram_extreme" / "cand_00.png"
    if ex.exists():
        e = ck.snap(Image.open(ex).convert("RGBA"))
        s_ims = list(o["charge_strike"][0])
        s_ims[0] = e
        iii_ims = o["charge_tell"][0] + s_ims + o["charge_recover"][0]
        st3 = still55.still(iii_ims, sum((o[n][1] for n in order), []), sum((o[n][2] for n in order), []), o["charge_tell"][4])
        nums["(iii) (i) + a drawn suspension extreme (batch 12)"] = {"generations": 6, "still": st3, "boil": round(boil(iii_ims), 3)}
        rows.append(("(iii) +extreme", played({"charge_tell": base["charge_tell"], "charge_strike": (s_ims, o["charge_strike"][3]), "charge_recover": base["charge_recover"]})))
    for take in (1, 2, 3):
        d = BATCH / f"13_ram_skel_take{take}"
        if not (d / "cand_05.png").exists():
            continue
        sk = [ck.snap(Image.open(d / f"cand_{i:02d}.png").convert("RGBA")) for i in range(6)]
        st4 = still55.still(sk, o["charge_strike"][1], o["charge_strike"][2], o["charge_tell"][4])
        nums[f"(iv) skeleton take {take} (the gallop)"] = {"generations": 3, "still": st4, "boil": round(boil(sk), 3)}
        rows.append((f"(iv) skel {take}", played({"charge_tell": base["charge_tell"], "charge_strike": (sk, o["charge_strike"][3]), "charge_recover": base["charge_recover"]})))
    if (OUT / "ram_ii.json").exists():
        pass
    anc = (64, 86)
    per_tick(rows, anc, OUT / "ram_ticks_1x.png", 1, 42, (14, 14, 116, 92))
    per_tick([(lab, s[30:70]) for lab, s in rows], anc, OUT / "ram_strike_3x.png", 3, 10, (14, 14, 116, 92))
    (OUT / "ram_numbers.json").write_text(json.dumps(nums, indent=1), encoding="utf-8", newline="\n")
    return nums


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "trooper"
    res = trooper() if which == "trooper" else ram()
    for k, v in res.items():
        print(k, v)

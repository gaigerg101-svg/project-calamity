"""Run 45 lane M: the Gold Bloom (the parry teacher): the Lantern Bloom recoloured to the parry gold (idle / hurt / death from the shipped sheet, flame -> #ffc934, core -> #fff08a, the magenta
cup -> dark amber) and three NEW clips authored on the rig: seed_tell (6 drawings: the bulb rises and sways, the tendrils spread, a gold halo grows), seed_spit (2: the bulb snaps forward),
seed_recover (4: it sags and settles). Gold means parry only: nothing else in the Forest wears this ramp.
python tools/r45m/rigs/gold_bloom.py [--write]
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import clipkit as ck  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = ck.ROOT
SRC = ROOT / "assets/enemies/forest/lantern_bloom/lantern_bloom.png"
OUT_DIR = ROOT / "assets/enemies/forest/gold_bloom"
WORK = ROOT / "proofs/r45/m/work/bloom"
PROOF = ROOT / "proofs/r45/m/bloom"
OY = 10
CELL_X = (64, 64 + OY)
ANCHOR_X = (32, 61 + OY)
GOLD = (0xff, 0xc9, 0x34)
GOLD_HI = (0xff, 0xf0, 0x8a)
GOLD_MID = (0xe0, 0x8a, 0x14)
GOLD_DK = (0x8a, 0x5a, 0x1e)
MAP = {(242, 169, 59): GOLD, (255, 200, 144): GOLD_HI, (148, 88, 122): GOLD_DK, (255, 122, 102): GOLD}


def recolour(im: Image.Image) -> Image.Image:
    out = im.convert("RGBA").copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            p = px[x, y]
            if p[3] > 0 and tuple(p[:3]) in MAP:
                c = MAP[tuple(p[:3])]
                px[x, y] = (c[0], c[1], c[2], 255)
    return out


def rig(src_rel: str, frames: list[dict]) -> dict:
    return {
        "source": src_rel, "keep_source_colours": True,
        "parts": [
            {"name": "bulb", "poly": [[20, 1 + OY], [45, 1 + OY], [45, 30.5 + OY], [20, 30.5 + OY]], "colours": "any", "pivot": [31, 30 + OY], "parent": "body", "z": 3},
            {"name": "claw_l", "poly": [[14, 30.5 + OY], [25.5, 30.5 + OY], [25.5, 43 + OY], [14, 43 + OY]], "colours": "any", "pivot": [24, 34 + OY], "parent": "body", "z": 2},
            {"name": "claw_r", "poly": [[34.5, 30.5 + OY], [44, 30.5 + OY], [44, 43 + OY], [34.5, 43 + OY]], "colours": "any", "pivot": [36, 34 + OY], "parent": "body", "z": 2},
            {"name": "body", "poly": None, "pivot": [30, 61 + OY], "parent": None, "z": 1},
        ],
        "frames": frames,
    }


def fr(dy: float = 0, dx: float = 0, rot: float = 0, claw: float = 0, halo: int = 0) -> dict:
    return {"bulb": {"dy": dy, "dx": dx, "rot": rot}, "claw_l": {"rot": -claw}, "claw_r": {"rot": claw}, "_halo": halo}


TELL = [fr(), fr(-1, 0, 0, 3), fr(-2, 0, -3, 6), fr(-3, 0, 3, 8, 1), fr(-4, 0, -2, 10, 2), fr(-4, 1, 2, 10, 2)]
SPIT = [fr(2, 5, 15, 3), fr(1, 4, 12, 1)]
RECOVER = [fr(3, 0, 8, 0), fr(2, 1, -5, 2), fr(1, 0, 3, 1), fr(0, 0, 0, 0)]
HOLDS = {"seed_tell": [7, 7, 7, 7, 7, 7], "seed_spit": [2, 2], "seed_recover": [12, 10, 10, 8]}
META = {k: {"holds": v, "fps": 10, "loop": False} for k, v in HOLDS.items()}


def halo(f: "ck.Frame", level: int) -> None:
    """A gold halo round the bulb: level 1 one ring of dark amber, 2 a second ring of gold. Solid pixels outside the silhouette only."""
    for ring, col in ((1, GOLD_DK), (2, GOLD_MID)):
        if ring > level:
            break
        px = f.px
        W, H = f.im.size
        pts = []
        for y in range(2, 30 + OY):
            for x in range(W):
                if px[x, y][3] == 0:
                    near = any(0 <= x + dx < W and 0 <= y + dy < H and px[x + dx, y + dy][3] > 0 and (px[x + dx, y + dy][0] > 200 or px[x + dx, y + dy][:3] in (GOLD_MID, GOLD_DK)) for dx in range(-ring, ring + 1) for dy in range(-ring, ring + 1) if abs(dx) + abs(dy) <= ring)
                    if near:
                        pts.append((x, y))
        for (x, y) in pts:
            f.put(x, y, col)


def main() -> None:
    write = "--write" in sys.argv
    WORK.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(SRC).convert("RGBA")
    src_gold = WORK / "src_idle_gold.png"
    can = Image.new("RGBA", CELL_X, (0, 0, 0, 0))
    can.alpha_composite(recolour(sheet.crop((0, 0, 64, 64))), (0, OY))
    can.save(src_gold)
    ck.use_source_colours(src_gold)
    rel = str(src_gold.relative_to(ROOT)).replace("\\", "/")
    frames = TELL + SPIT + RECOVER
    baked = ck.bake(rig(rel, frames), WORK / "bake")
    names = ["seed_tell"] * len(TELL) + ["seed_spit"] * len(SPIT) + ["seed_recover"] * len(RECOVER)
    out: dict[str, list[Image.Image]] = {"seed_tell": [], "seed_spit": [], "seed_recover": []}
    for i, (nm, im) in enumerate(zip(names, baked)):
        f = ck.Frame(im)
        halo(f, int(frames[i]["_halo"]))
        out[nm].append(f.done())
    ck.contact_sheet(out, PROOF / "gold_bloom_r45_3x.png", PROOF / "gold_bloom_r45_sil_3x.png", holds=HOLDS)
    ck.animatic_gif([(out["seed_tell"], HOLDS["seed_tell"]), (out["seed_spit"], HOLDS["seed_spit"]), (out["seed_recover"], HOLDS["seed_recover"])], PROOF / "gold_bloom_r45_animatic.gif")
    for nm, frs in out.items():
        print(nm, len(frs), "min neighbour diff %", round(min(ck.diff_pct(frs[i], frs[i + 1]) for i in range(len(frs) - 1)), 1))
    if write:
        OUT_DIR.mkdir(parents=True, exist_ok=True)
        # the base sheet: idle (4), hurt (2), death (4): the shipped drawings, recoloured; cell 64 x 64, anchor (32, 61)
        meta = json.loads((ROOT / "assets/enemies/forest/lantern_bloom/lantern_bloom.json").read_text(encoding="utf-8"))
        rows = [("idle", 0), ("hurt", 3), ("death", 4)]
        cols = max(int(meta["clips"][n]["frames"]) for n, _ in rows)
        base = Image.new("RGBA", (cols * 64, len(rows) * 64), (0, 0, 0, 0))
        clips = {}
        for r, (n, srow) in enumerate(rows):
            cd = meta["clips"][n]
            for k in range(int(cd["frames"])):
                base.alpha_composite(recolour(sheet.crop((k * 64, srow * 64, (k + 1) * 64, (srow + 1) * 64))), (k * 64, r * 64))
            clips[n] = {"row": r, "frames": int(cd["frames"]), "fps": int(cd["fps"]), "loop": bool(cd["loop"])}
        base.save(OUT_DIR / "gold_bloom.png")
        jm = {"cell": [64, 64], "anchor": [32, 61], "clips": clips, "_about": "Run 45 M: the Lantern Bloom's idle / hurt / death recoloured to the parry gold (tools/r45m/rigs/gold_bloom.py); the new clips are in the extra sheet"}
        (OUT_DIR / "gold_bloom.json").write_text(json.dumps(jm, indent=1), encoding="utf-8", newline="\n")
        entry = ck.write_extra_sheet(OUT_DIR / "gold_bloom_r45.png", out, CELL_X, ANCHOR_X, META)
        ck.merge_extra(OUT_DIR / "gold_bloom.json", entry)
        print("wrote", OUT_DIR)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Run 09 A4: the weapon tier looks (sword, bow, magic) as data: recolour + 1 px glow rim (tier 4+) + a particle (tier 6+).
Never a new drawing: the tier sheets are the tier-1 drawings with their colours swapped (game/combat/weapon_tier.gdshader does it on the GPU,
exact colour match, alpha stays 0/255) and a 1 px rim drawn OUTSIDE the silhouette in one glow colour.

    python -I tools/pixellab/weapon_tier_looks.py          # writes data/weapon_looks.json, checks every colour against art/palette.json

The tier names follow data/gear.json (Steel .. Ichor Blade, Ash Bow .. Ichor Recurve, Violet .. Ichor Star).
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PAL = json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))


def master() -> set[str]:
    out: set[str] = set()
    def walk(v: object) -> None:
        if isinstance(v, str) and v.startswith("#") and len(v) == 7:
            out.add(v.lower())
        elif isinstance(v, dict):
            for x in v.values():
                walk(x)
        elif isinstance(v, list):
            for x in v:
                walk(x)
    walk(PAL.get("master"))
    walk(PAL.get("extended"))
    walk(PAL.get("ramps"))
    return out


# Sword (assets/approved/hero_pl/sword/sword_t1.png): blade b8a58a (body) d9cbb0 (light) f4eee0 (edge), guard b08d57, grip 3b221f 6b4230 9c6a42.
SWORD_SRC = ["#b8a58a", "#d9cbb0", "#f4eee0", "#b08d57"]
SWORD = {
    1: (["#b8a58a", "#d9cbb0", "#f4eee0", "#b08d57"], ""),
    2: (["#766c98", "#b5b4d0", "#f8f2e0", "#b08d57"], ""),
    3: (["#766c98", "#b5b4d0", "#ff7a66", "#e0314a"], ""),
    4: (["#9a1d3c", "#e0314a", "#ff7a66", "#b5b4d0"], "#e0314a"),
    5: (["#4e1030", "#9a1d3c", "#e0314a", "#b5b4d0"], "#ff7a66"),
    6: (["#4e1030", "#9a1d3c", "#ffc934", "#ffc934"], "#ff7a66"),
    7: (["#9a1d3c", "#e08a14", "#fff08a", "#ffc934"], "#ffc934"),
    8: (["#e08a14", "#ffc934", "#fff08a", "#f8f2e0"], "#fff08a"),
}
# Bow + arrow (bow_layer.py / bow_clip.py): limbs 3b221f 6b4230 9c6a42, wrap 14808a, tips/fletching 2ed0be, string/head b5b4d0, head light f4eee0.
BOW_SRC = ["#3b221f", "#6b4230", "#9c6a42", "#14808a", "#2ed0be", "#b5b4d0", "#f4eee0"]
BOW = {
    1: (["#3b221f", "#6b4230", "#9c6a42", "#14808a", "#2ed0be", "#b5b4d0", "#f4eee0"], ""),
    2: (["#3b221f", "#6b4230", "#b08d57", "#14808a", "#2ed0be", "#b5b4d0", "#f4eee0"], ""),
    3: (["#0c3f4c", "#14808a", "#2ed0be", "#0c3f4c", "#9af5dc", "#b5b4d0", "#f4eee0"], ""),
    4: (["#3b221f", "#6b4230", "#9c6a42", "#e08a14", "#ffc934", "#b5b4d0", "#f4eee0"], "#2ed0be"),
    5: (["#0c3f4c", "#14808a", "#2ed0be", "#e08a14", "#ffc934", "#b5b4d0", "#f4eee0"], "#9af5dc"),
    6: (["#0c3f4c", "#14808a", "#2ed0be", "#e08a14", "#ffc934", "#ffc934", "#fff08a"], "#9af5dc"),
    7: (["#0c3f4c", "#14808a", "#9af5dc", "#ffc934", "#fff08a", "#fff08a", "#f8f2e0"], "#ffc934"),
    8: (["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0", "#fff08a", "#f8f2e0"], "#fff08a"),
}
# Magic: the bolt is a pixelfx sheet in the arcanum ramp (WeaponTiers' fx swap recolours it); the hand glow = a 1 px rim on the casting hand.
MAGIC_SRC = ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff"]
MAGIC = {
    1: (["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff"], ""),
    2: (["#2e2273", "#5b47c9", "#d0c8ff", "#f8f2e0"], ""),
    3: (["#5b47c9", "#8f80f0", "#d0c8ff", "#f8f2e0"], ""),
    4: (["#2e2273", "#5b47c9", "#8f80f0", "#f8f2e0"], "#8f80f0"),
    5: (["#2e2273", "#2e2273", "#5b47c9", "#d0c8ff"], "#d0c8ff"),
    6: (["#2e2273", "#5b47c9", "#ffc934", "#fff08a"], "#d0c8ff"),
    7: (["#5b47c9", "#e08a14", "#ffc934", "#fff08a"], "#ffc934"),
    8: (["#8a4410", "#e08a14", "#ffc934", "#fff08a"], "#fff08a"),
}
NO_GLOW = {"ferrum"}  # GG, 9 Nov (playing main): "remove glow from sword, it looks bad": no rim on the blade at any tier (sparks stay)
PARTICLE_FROM = 6  # the particle id comes from data/fx_picks.json (lead pick, GG to confirm)


def table(src: list[str], tiers: dict, glow_on: bool = True) -> dict:
    out = {}
    for t, (to, glow) in tiers.items():
        assert len(to) == len(src)
        out[str(t)] = {"to": to, "glow": glow if glow_on else "", "particle": t >= PARTICLE_FROM}
        if not glow_on and glow:
            out[str(t)]["spark2"] = glow  # the sparks' second colour (the arms of the plus); never drawn on the blade
    return {"from": src, "tiers": out}


def main() -> int:
    data = {"about": "Run 09 A4: tools/pixellab/weapon_tier_looks.py. Tier n = the tier-1 drawing with `from` colours swapped for tier n's `to`, plus a 1 px rim in `glow` outside the silhouette (tier 4+), plus the particle pick (tier 6+). game/combat/weapon_look.gd",
            "ferrum": table(SWORD_SRC, SWORD, "ferrum" not in NO_GLOW), "sagitta": table(BOW_SRC, BOW), "arcanum": table(MAGIC_SRC, MAGIC)}
    ok = master()
    bad = []
    for w in ("ferrum", "sagitta", "arcanum"):
        for c in data[w]["from"]:
            if c not in ok:
                bad.append(f"{w} from {c}")
        for t, row in data[w]["tiers"].items():
            for c in row["to"] + ([row["glow"]] if row["glow"] else []):
                if c.lower() not in ok:
                    bad.append(f"{w} t{t} {c}")
    if bad:
        raise SystemExit("off-palette: " + ", ".join(bad))
    (ROOT / "data" / "weapon_looks.json").write_text(json.dumps(data, indent=1), encoding="utf-8")
    print("data/weapon_looks.json written, every colour in art/palette.json")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

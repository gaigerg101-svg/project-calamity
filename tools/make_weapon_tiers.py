#!/usr/bin/env python3
"""Run 03 A4: writes data/weapon_tiers.json (8 tiers x 4 weapons). Every colour is a master palette colour (art/palette.json).

    python tools/make_weapon_tiers.py

Per tier: the 12 colour CLASSES of the hero's weapon drawing (hi, a, b, d = the blade's lit edge, body, shade, back; gold, gold_d = guard / limb
tips; grip, grip_d; gem; wood; ink; dark) mapped to palette colours, the 4 colours that replace the school's effect ramp (fx), and the stats
(damage x, reach x). Tiers 2, 3, 5, 6, 7 are a palette shift plus a small bump; tier 4 and 8 are the BIG weapon (a bigger sprite and a new attack
look, sheets named <id>_t4). base_dps is the held DPS at tier 1 from docs/design/TYPES_BALANCE.md; dps = base_dps x damage.
"""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
P = {c["name"]: c["hex"] for c in json.loads((ROOT / "art" / "palette.json").read_text(encoding="utf-8"))["master"]}
CLASSES = ["hi", "a", "b", "d", "gold", "gold_d", "grip", "grip_d", "gem", "wood", "ink", "dark"]
BASE = {"hi": P["white"], "a": P["steel"], "b": P["lavender"], "d": P["cloth_mid"], "gold": P["ichor_3"], "gold_d": P["ichor_2"],
        "grip": P["leather_mid"], "grip_d": P["leather_dark"], "gem": P["ferrum_3"], "wood": P["leather_tan"], "ink": P["ink"], "dark": P["night"]}
STATS = [  # damage x, reach x (melee hit rects; the big tiers match the drawn arc: the sword arc front is 62 px at tier 4 against a 53 px hit rect at tier 1)
    (1.00, 1.00), (1.08, 1.02), (1.16, 1.04), (1.35, 1.17), (1.45, 1.18), (1.58, 1.19), (1.72, 1.20), (2.00, 1.22)]
GLOW = [0.0, 0.0, 0.0, 1.15, 1.2, 1.25, 1.3, 1.4]  # HDR of the whole drawn weapon (the edge has its own glow on the big tiers)
BASE_DPS = {"ferrum": 8.55, "sagitta": 8.90, "arcanum": 9.30, "umbra": 8.15}


def school(n1, n2, n3, n4):
    return [P[n1], P[n2], P[n3], P[n4]]


SCHOOLS = {
    "ferrum": school("ferrum_1", "ferrum_2", "ferrum_3", "ferrum_4"),
    "sagitta": school("sagitta_1", "sagitta_2", "sagitta_3", "sagitta_4"),
    "arcanum": school("arcanum_1", "arcanum_2", "arcanum_3", "arcanum_4"),
    "umbra": school("umbra_2", "umbra_2", "umbra_3", "umbra_4"),
}
NAMES = {
    "ferrum": ["Steel", "Tempered", "Crimson Edge", "Bloodsteel", "Dark Crimson", "Gold-Edged", "Ichor Edge", "Ichor Blade"],
    "sagitta": ["Ash Bow", "Waxed Limbs", "Teal Limbs", "Gilt Recurve", "Deep Teal", "Gold-Strung", "Ichor String", "Ichor Recurve"],
    "umbra": ["Iron Daggers", "Amber Hilts", "Night Edge", "Sickle Pair", "Black Amber", "Gold-Edged", "Ichor Edge", "Ichor Sickles"],
    "arcanum": ["Violet", "Bright Violet", "Pale Violet", "Missiles", "Deep Violet", "Gold Sparks", "Ichor Core", "Ichor Star"],
}


def weapon_palette(w: str, t: int) -> dict:
    s1, s2, s3, s4 = SCHOOLS[w]
    white, steel, lav, cloth = P["white"], P["steel"], P["lavender"], P["cloth_mid"]
    i2, i3, i4 = P["ichor_2"], P["ichor_3"], P["ichor_4"]
    night, dusk, ink = P["night"], P["dusk"], P["ink"]
    if w == "umbra":  # dark violet-black with amber edges
        s1, s2, s3, s4 = night, dusk, P["umbra_2"], P["umbra_3"]
        amb, ambh = P["umbra_3"], P["umbra_4"]
        rows = {
            1: [white, steel, lav, cloth, i3, i2],
            2: [white, steel, lav, cloth, amb, P["umbra_2"]],
            3: [amb, cloth, dusk, night, amb, P["umbra_2"]],
            4: [ambh, dusk, night, ink, amb, P["umbra_2"]],
            5: [amb, dusk, night, ink, P["umbra_2"], i2],
            6: [i4, dusk, night, ink, i3, i2],
            7: [i4, cloth, dusk, night, i4, i3],
            8: [i4, i3, dusk, ink, white, i4],
        }[t]
    else:
        rows = {
            1: [white, steel, lav, cloth, i3, i2],
            2: [white, steel, lav, cloth, s3, s2],
            3: [s4, steel, s2, s1, s3, s2],
            4: [white, s3, s2, s1, i3, i2],
            5: [s4, s3, s2, s1, i2, P["ichor_1"]],
            6: [i4, s3, s2, s1, i3, i2],
            7: [i4, i3, s3, s2, i4, i3],
            8: [white, i4, i3, i2, white, i4],
        }[t]
    pal = dict(BASE)
    for k, v in zip(CLASSES[:6], rows):
        pal[k] = v
    if w == "sagitta" and t >= 2:  # the string is class a: teal at 2-3, gold on the big and top tiers
        pass
    return pal


def fx_ramp(w: str, t: int) -> list:
    s1, s2, s3, s4 = SCHOOLS[w]
    i1, i2, i3, i4 = P["ichor_1"], P["ichor_2"], P["ichor_3"], P["ichor_4"]
    return {1: [s1, s2, s3, s4], 2: [s1, s2, s3, s4], 3: [s1, s2, s4, P["white"]], 4: [s2, s3, s4, P["white"]],
            5: [s1, s3, s4, P["white"]], 6: [s2, s3, i3, i4], 7: [s2, i2, i3, i4], 8: [i1, i2, i3, i4]}[t]


def main() -> None:
    out = {"schema": 1, "classes": CLASSES, "fx_from": {w: SCHOOLS[w] for w in SCHOOLS}, "base_dps": BASE_DPS, "big_tiers": [4, 8],
           "about": "Run 03 A4. Tiers 2,3,5,6,7: palette + small bump. Tier 4 / 8: the big weapon (sheet set upper_wpn4, <fx>_t4 attack sheets, wider reach). Written by tools/make_weapon_tiers.py.",
           "weapons": {}}
    for w in ("ferrum", "arcanum", "sagitta", "umbra"):
        tiers = []
        for t in range(1, 9):
            dmg, reach = STATS[t - 1]
            tiers.append({"tier": t, "name": NAMES[w][t - 1], "damage": dmg, "reach": reach if w in ("ferrum", "umbra") else 1.0,
                          "big": t in (4, 8), "glow": GLOW[t - 1], "dps": round(BASE_DPS[w] * dmg, 2),
                          "palette": [weapon_palette(w, t)[c] for c in CLASSES], "fx": fx_ramp(w, t)})
        out["weapons"][w] = {"label": w.upper(), "tiers": tiers}
    (ROOT / "data" / "weapon_tiers.json").write_text(json.dumps(out, indent=1), encoding="utf-8")
    master = set(P.values())
    bad = [(w, t["tier"], c) for w, d in out["weapons"].items() for t in d["tiers"] for c in t["palette"] + t["fx"] if c not in master]
    print("wrote data/weapon_tiers.json;", "off-palette:", bad or "none")


main()

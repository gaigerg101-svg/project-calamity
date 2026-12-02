#!/usr/bin/env python3
"""Run 61 lane S (N10): the table "every enemy kind on the route x (tell, attack, hurt, death) = a file", from the data as it is (no Godot).

  python tools/r61s/kind_table.py [--off]     --off: as with SOUND > R61 SFX OFF (Run 60's layers only)
Order of who answers a cell (the game's own order): the kind's data json "sounds" (SoundCues id) > R61 (data/audio/r61_sfx.json, row ON) >
R53 bank (Snow / Wasteland: tells, the bell's toll; a hurt there is only the material hit layer) > R60 family (tell, hurt; deaths: root / generic).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROUTE = {  # area -> kinds (TODAY_D, 1 Dec)
    "yard + Deep": ["forest_root_thrall"],
    "Forest": ["forest_mawroot", "forest_logroller", "forest_hanging_husk", "forest_sap_lurker", "forest_gold_bloom", "forest_lantern_bloom", "forest_rot_crow",
               "forest_sporemoth", "forest_burrow_maw"],
    "Snow": ["snow_pilgrim", "snow_warden", "snow_wisp", "snow_cub", "snow_ram", "snow_bell", "snow_stump", "snow_tortoise", "fencer_r54", "cantor_r55"],
    "Wasteland": ["wl_trooper", "wl_grenadier", "wl_mule", "wl_kite", "sapper_r55"],
}
SNOW_WASTE = set(ROUTE["Snow"]) | set(ROUTE["Wasteland"])


def _data(kind: str) -> dict:
    for p in (ROOT / "data" / "enemies" / f"{kind}.json", ROOT / "game" / "enemies" / "forest" / f"{kind}.json", ROOT / "data" / "enemies" / "r54" / f"{kind}.json",
              ROOT / "data" / "enemies" / "r55" / f"{kind}.json"):
        if p.exists():
            return json.loads(p.read_text(encoding="utf-8"))
    return {}


def main() -> int:
    off = "--off" in sys.argv
    r61 = json.loads((ROOT / "data" / "audio" / "r61_sfx.json").read_text(encoding="utf-8"))
    r60 = json.loads((ROOT / "data" / "audio" / "r60_sfx.json").read_text(encoding="utf-8"))
    bank = json.loads((ROOT / "data" / "audio_r53" / "bank.json").read_text(encoding="utf-8")).get("enemy_sounds", {})
    fam = r60.get("enemy_family", {})
    print("| area | kind | tell | attack | hurt | death |")
    print("|---|---|---|---|---|---|")
    empty = 0
    own = 0
    for area, kinds in ROUTE.items():
        for k in kinds:
            snd = _data(k).get("sounds", {})
            cells = []
            for w in ("tell", "attack", "hurt", "die"):
                c = ""
                gen = snd.get(w) in r61.get("generic", ["enemy_die"]) or bool(r61.get("enemies", {}).get(k, {}).get("over_data"))
                if snd.get(w) and (off or not gen or not r61.get("enemies", {}).get(k, {}).get(w)):
                    c = f"data: {snd[w]}" + (" (generic)" if snd.get(w) in r61.get("generic", ["enemy_die"]) else "")
                elif not off and r61.get("enemies", {}).get(k, {}).get(w):
                    ev = r61["enemies"][k][w]
                    src = "GG el61" if r61['events'][ev].get('src') == 'el61' else "R61 PixelLab"
                    c = f"**{src}: {Path(r61['events'][ev]['files'][0]).name.replace('_1.wav', '').replace('_01.wav', '')}**"
                    own += 1
                elif k in SNOW_WASTE and w in ("tell", "attack") and bank.get(k, {}).get(w):
                    c = f"R53 bank: {bank[k][w]}"
                elif k not in SNOW_WASTE and w == "tell" and (fam.get(k, ["", ""])[0]):
                    c = f"R60 family: {fam[k][0]}"
                elif k not in SNOW_WASTE and w == "hurt":
                    c = f"R60 family: {(fam.get(k, ['', 'flesh'])[1] or 'flesh')}"
                elif w == "die":
                    c = "R60: die_root" if (fam.get(k, [''])[0] == "root") else "R60: enemy_die (generic)"
                if not c:
                    c = "(none)" if not (k in SNOW_WASTE and w == "hurt") else "(hit layer only)"
                    empty += 1
                cells.append(c)
            print(f"| {area} | {k} | " + " | ".join(cells) + " |")
    print()
    print(f"empty cells: {empty}; cells answered by R61's own sound: {own}" + (" (as with R61 SFX OFF)" if off else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

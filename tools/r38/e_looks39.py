#!/usr/bin/env python3
"""Run 39 lane E: the last three shared shots (the Burrow Maw's root glob, the Gullet Miner's ore chunk, the Grenadier's bomb). Same pipeline as tools/r38/e_looks.py
(pixelfx candidates -> game-export -> contact sheet -> pick page -> baked sheet), the pages go to proofs/fx_pick/r39_e_<look>.html.

  python tools/r38/e_looks39.py render root_glob | sheet root_glob | page root_glob | bake root_glob
"""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import e_looks as L  # noqa: E402

ROOT_HOT = ["#12081a", "#2a1a14", "#6b4230", "#3f6a3a", "#86b04a", "#e0314a", "#ff5a5a", "#ffd8c0"]
ORE_HOT = ["#12081a", "#2a2230", "#5a4a58", "#8a7a80", "#b88a3a", "#e0314a", "#ff5a5a", "#ffd8c0"]
BOMB_HOT = ["#12081a", "#3b221f", "#6b4230", "#8a4410", "#bf5700", "#e0314a", "#ff5a5a", "#ffd8c0"]
ANG8 = L.ANG8

L.LOOKS.update({
    "root_glob": {  # the Burrow Maw's spit: a knot of root with thorns, arcs, bursts into thorns where it lands
        "bg": L.BG_FOREST,
        "cands": {
            "A": {"fx": "nature/boulder", "opts": {"palette": ROOT_HOT}, "angles": [0], "snap": "root_hot", "crop": [28, 28]},
            "B": {"fx": "projectiles/plasma-shot", "opts": {"palette": ROOT_HOT, "size": 5, "speed": 40}, "angles": [0], "snap": "root_hot", "crop": [32, 24], "dx": -8},
            "C": {"fx": "nature/thorns", "opts": {"palette": ROOT_HOT}, "angles": [0], "snap": "root_hot", "crop": None},
        },
    },
    "ore_chunk": {  # the Gullet Miner's thrown ore: a tumbling chunk of rock with bronze veins; bounces once
        "bg": L.BG_FOREST,
        "cands": {
            "A": {"fx": "nature/boulder", "opts": {"palette": ORE_HOT}, "angles": [0], "snap": "ore_hot", "crop": [28, 28]},
            "B": {"fx": "projectiles/cannonball", "opts": {"palette": ORE_HOT}, "angles": [0], "snap": "ore_hot", "crop": [32, 24], "dx": -6},
            "C": {"fx": "calamity/ichor-shard", "opts": {"palette": ORE_HOT}, "angles": [0], "snap": "ore_hot", "crop": [40, 44]},
        },
    },
    "bomb": {  # the Grenadier's fused bomb: an iron ball with a spitting fuse, lands, a solid ring counts the fuse down
        "bg": L.BG_FOREST,
        "cands": {
            "A": {"fx": "projectiles/cannonball", "opts": {"palette": BOMB_HOT}, "angles": [0], "snap": "bomb_hot", "crop": [32, 24], "dx": -6},
            "B": {"fx": "explosions/grenade", "opts": {"palette": BOMB_HOT}, "angles": [0], "snap": "bomb_hot", "crop": [48, 40]},
            "C": {"fx": "explosions/smoke-bomb", "opts": {"palette": BOMB_HOT}, "angles": [0], "snap": "bomb_hot", "crop": [40, 40]},
        },
    },
})
L.ENEMY.update({
    "root_glob": ("assets/enemies/forest/burrow_maw/burrow_maw.png", 47, (0, 2), (22, 47), (-10, -28), "arc", L.BG_FOREST),
    "ore_chunk": ("assets/enemies/gullet_miner/gullet_miner.png", 47, (0, 2), (22, 47), (-10, -28), "arc", L.BG_FOREST),
    "bomb": ("assets/enemies/wl_grenadier/wl_grenadier.png", 47, (0, 2), (22, 47), (-10, -28), "arc", L.BG_FOREST),
})

if __name__ == "__main__":
    cmd, look = sys.argv[1], sys.argv[2]
    if cmd == "render":
        for cell, c in L.cfg(look)["cands"].items():
            L.run_export(look, cell, c)
    elif cmd == "sheet":
        L.sheet(look)
    elif cmd == "bake":
        L.bake(look)
    elif cmd == "page":
        L.page(look)
        src = os.path.join(L.ROOT, "proofs", "fx_pick", f"r38_e_{look}.html")
        dst = os.path.join(L.ROOT, "proofs", "fx_pick", f"r39_e_{look}.html")
        if os.path.exists(src):
            t = open(src, encoding="utf-8").read().replace("Run 38 lane E", "Run 39 lane E").replace("r38 E pick", "r39 E pick").replace("r38e_", "r39e_")
            open(dst, "w", encoding="utf-8").write(t)
            os.remove(src)
            print(dst)

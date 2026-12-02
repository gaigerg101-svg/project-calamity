#!/usr/bin/env python3
"""make_recipes: writes the path finisher recipes into tools/pixelfx/calamity-recipes-proj.json (keeps every other key).

One effect file per path (tools/pixelfx/src/fx/calamity/path-*.js) is baked at five sizes, one per tier from the pick (4) up: `grow` is
1.0, 1.15, 1.3, 1.45, 1.6 (data/upgrade_paths.json "grow"), and tier 8 is the gold Ichor version. Ids: path_<name> (tier 4), path_<name>_g1..g3 (5-7),
path_<name>_t8 (8; path_ember_pillar for Ember, which also stands a flame pillar), path_smite (the Ichor extra for every path).
Run:  python tools/paths/make_recipes.py   then   python tools/paths/build_paths.py all
"""
import json
from pathlib import Path

P = Path(__file__).resolve().parents[2] / "tools" / "pixelfx" / "calamity-recipes-proj.json"
GROW = [1.0, 1.15, 1.3, 1.45, 1.6]
GOLD = ["#8a4410", "#8a4410", "#e08a14", "#e08a14", "#ffc934", "#ffc934", "#fff08a", "#f8f2e0"]
PATHS = {
    "blood": {"effect": "calamity/path-blood", "pal": ["#4e1030", "#4e1030", "#9a1d3c", "#9a1d3c", "#e0314a", "#e0314a", "#ff7a66", "#f8f2e0"],
              "gold": GOLD, "snap": "ferrum,ichor,white,ink", "ramp": "ferrum", "hits": [0.02, 0.08], "t8": "path_blood_t8", "tail": 6},
    "ember": {"effect": "calamity/path-ember", "pal": ["#4e1030", "#8a4410", "#bf5700", "#e8823a", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"],
              "gold": ["#8a4410", "#bf5700", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0", "#f8f2e0"], "snap": "ferrum,umbra,ichor,white,ink",
              "ramp": "umbra", "hits": [0.08, 0.2], "t8": "path_ember_pillar", "tail": 6, "t8opts": {"pillar": 1}},
    "storm": {"effect": "calamity/path-storm", "pal": ["#2e2273", "#2e2273", "#4666e0", "#4666e0", "#8f80f0", "#d0c8ff", "#f8f2e0", "#f8f2e0"],
              "gold": ["#8a4410", "#8a4410", "#e08a14", "#e08a14", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], "snap": "arcanum,ink_blue,ichor,white,ink",
              "ramp": "arcanum", "hits": [0.0, 0.07], "t8": "path_storm_t8", "tail": 4},
    "starfall": {"effect": "calamity/path-starfall", "pal": ["#2e2273", "#5b47c9", "#8f80f0", "#d0c8ff", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"],
                 "gold": ["#8a4410", "#e08a14", "#ffc934", "#fff08a", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], "snap": "arcanum,ichor,white,ink",
                 "ramp": "arcanum", "hits": [0.1, 0.17, 0.24], "t8": "path_starfall_t8", "tail": 4},
}

STATUS = [
    ("bleeding", ["#350711", "#4e1030", "#9a1d3c", "#e0314a", "#ff7a66", "#ffb0a0", "#f8f2e0", "#f8f2e0"], "ferrum,white,ink", "ferrum"),
    ("burning", ["#4e1030", "#8a4410", "#bf5700", "#e8823a", "#ffc934", "#fff08a", "#f8f2e0", "#f8f2e0"], "ferrum,umbra,ichor,white,ink", "umbra"),
    ("shocked", ["#2e2273", "#2e2273", "#4666e0", "#4666e0", "#8f80f0", "#d0c8ff", "#f8f2e0", "#f8f2e0"], "arcanum,ink_blue,white,ink", "arcanum"),
]


def entry(effect, opts, snap, ramp, hits, tail, note):
    return {"effect": effect, "opts": opts, "angles": [0], "angle_opt": "angle", "snap": snap, "ramp": ramp, "kind": "boss", "max": 160, "pad": 1,
            "fps": 30, "tail_min": tail, "hits": hits, "freeze": 0.05, "_note": note}


def main() -> None:
    d = json.loads(P.read_text(encoding="utf-8"))
    for k in [k for k in d if k.startswith(("path_", "status_"))]:
        del d[k]
    for name, s in PATHS.items():
        ids = [f"path_{name}", f"path_{name}_g1", f"path_{name}_g2", f"path_{name}_g3", s["t8"]]
        for i, gid in enumerate(ids):
            gold = i == 4
            opts = {"palette": s["gold"] if gold else s["pal"], "grow": GROW[i]}
            if gold:
                opts.update(s.get("t8opts", {}))
            d[gid] = entry(s["effect"], opts, s["snap"], s["ramp"], s["hits"], s["tail"],
                           f"Run 05 C3: {name} finisher at tier {4 + i} (grow {GROW[i]}{', gold Ichor' if gold else ''})")
    for kind, pal, snap, ramp in STATUS:
        d[f"status_{kind}"] = {"effect": "calamity/status-mark", "opts": {"palette": pal, "kind": kind}, "angles": [0], "angle_opt": "angle", "snap": snap,
                               "ramp": ramp, "kind": "arc", "max": 64, "pad": 1, "fps": 20, "tail_min": 0, "loop": True,
                               "_note": f"Run 05 C3: the {kind} status loop on a body (feet at the pivot, 28x48)"}
    d["path_smite"] = entry("calamity/path-smite", {"palette": GOLD}, "ichor,white,ink", "ichor", [0.1], 4, "Run 05 C3: the Ichor extra (holy/smite fork) fired with every tier 8 path finisher")
    P.write_text(json.dumps(d, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(len([k for k in d if k.startswith("path_")]), "path recipes written")


if __name__ == "__main__":
    main()

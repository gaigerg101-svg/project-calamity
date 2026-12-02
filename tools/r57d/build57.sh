#!/bin/sh
# Run 57 lane D: the whole art pipeline in order (every step reads tools/r57d/src/, writes assets/bosses/wasteland/r57/ + data/bosses/r57_boss_rig*.json):
#   rig57 (bake every pose, full sheets) -> overlays57 (turret, pod, plate, vents, eye, blade) -> death57 (the wreck, the plates) -> fx57 (the bursts)
#   -> pack57 (the game's body atlases) -> arena57 (the arena's pictures + data)
set -e
R=/c/Users/gaige/calamity-demo-3-r57d/tools/r57d
python $R/rig57.py --export | grep -E "exported|changed\b" | grep -v " 0 changed" || true
python $R/overlays57.py | tail -1
python $R/death57.py
python $R/fx57.py | tail -1
python $R/pack57.py
python $R/arena57.py | tail -1
python $R/wreck57.py

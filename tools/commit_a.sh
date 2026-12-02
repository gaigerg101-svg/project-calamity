#!/bin/bash
# lane A helper: path-limited commit of lane A's block paths. usage: tools/commit_a.sh "message"
cd /c/Users/gaige/calamity-demo-3
PATHS=(
 game/combat game/components game/actors game/ui game/relics
 data/attacks data/skills.json data/fx_catalog.json
 data/anim/hero_sagitta.json data/anim/hero_umbra.json data/anim/hero_arcanum_beam.json data/anim/hero_parry_sagitta.json data/anim/hero_parry_umbra.json data/anim/hero_locomotion.json
 tools/hero_art tools/run_suite_a.sh tools/commit_a.sh tools/tests/test_weapon_layer.py tools/tests/test_motion_check.py
 tools/pixelfx/calamity-recipes.json tools/pixelfx/src/fx/calamity/arcane-laser.js tools/pixelfx/src/fx/calamity/plasma-bolt.js tools/pixelfx/src/fx/calamity/arcane-ray.js
 tools/pixelfx/src/fx/calamity/hero_blink.js tools/pixelfx/src/fx/calamity/hero_rig.js tools/pixelfx/src/fx/calamity/hero_poses.js
 assets/approved/hero_rig
 assets/approved/fx/arcanum_laser assets/approved/fx/arcanum_ray assets/approved/fx/sagitta_plasma assets/approved/fx/sagitta_arrow assets/approved/fx/sagitta_arrow_heavy
 assets/approved/fx/umbra_blink_in assets/approved/fx/umbra_blink_out assets/approved/fx/umbra_cut_3 assets/approved/fx/umbra_cut_l assets/approved/fx/umbra_cut_r
 assets/wip/fx/arcanum_laser assets/wip/fx/arcanum_ray assets/wip/fx/sagitta_plasma assets/wip/fx/sagitta_arrow assets/wip/fx/sagitta_arrow_heavy
 assets/wip/fx/umbra_blink_in assets/wip/fx/umbra_blink_out assets/wip/fx/umbra_cut_3 assets/wip/fx/umbra_cut_l assets/wip/fx/umbra_cut_r
 rooms/combat project.godot tools/setup_input.gd
 proofs/n2/a4 docs/reports/night02/A4.md tests/tapes/final
)
# only paths that exist and have changes
EXIST=()
for p in "${PATHS[@]}"; do [ -e "$p" ] && EXIST+=("$p"); done
# extra: tests of this block (a4_*), and the ones this block touched (list in TESTS_A, one per line, optional file)
for f in tests/a4_*.gd tests/a4_*.gd.uid; do [ -e "$f" ] && EXIST+=("$f"); done
if [ -f tools/commit_a_tests.txt ]; then while read -r f; do [ -n "$f" ] && [ -e "$f" ] && EXIST+=("$f"); done < tools/commit_a_tests.txt; fi
git add -f "${EXIST[@]}" 2>&1 | grep -v "^warning" | head
git commit -m "$1

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" -- "${EXIST[@]}" 2>&1 | tail -4

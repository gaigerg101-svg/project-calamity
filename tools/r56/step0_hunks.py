#!/usr/bin/env python3
"""Run 56 lead (step 0 item 7): the lead-owned hunks, added BEFORE the lanes branch. Every edit hits exactly ONE site (asserted: Run 22
lesson 1) and sits inside `# R56 begin` / `# R56 end`. Re-running is refused (the markers are already there).

  python tools/r56/step0_hunks.py
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def edit(rel: str, old: str, new: str) -> None:
    p = ROOT / rel
    s = p.read_text(encoding="utf-8")
    assert new not in s, f"{rel}: already applied"
    assert s.count(old) == 1, f"{rel}: expected 1 site of {old!r}, found {s.count(old)}"
    p.write_text(s.replace(old, new), encoding="utf-8", newline="\n")
    print("OK", rel)


F2 = "game/ui/menus/f2_tunables.gd"
ROWS_BLOCK = '''

# R56 begin: the lead (Run 56). Six WORLD rows, OFF until the meters and the lead's look (docs/goal56/ANSWERS.md 12); a default flips in
# R56_*_DEFAULT (and MIGRATIONS[19]). Every R56 hunk in a shared file asks R56Scope (tutorial / ghost / recap / backgrounds / anim / assets),
# never a row: no R56 row acts in the finale; the lesson format acts only in the starting tutorial's places (home, the town, the yard, the Forest).
const R56_TUTORIAL: StringName = &"r56_tutorial"  ## lane T: the starting tutorial as lesson screens (one input a screen, a cap for every step, the twice-gate, the safe return, the first meetings)
const R56_GHOST: StringName = &"r56_ghost"  ## lane T: the silhouette that shows a move (two lessons only; lives inside the lesson format)
const R56_RECAP: StringName = &"r56_recap"  ## lane T: the recap stretch before the Sapheart's approach
const R56_BACKGROUNDS: StringName = &"r56_backgrounds"  ## lane B: the new painted bands and landmarks of the first minutes' places (a place is switched by its data file)
const R56_ANIM: StringName = &"r56_anim"  ## lane A: the first minutes' animation (the yard's reactions, the first enemies' own clips, idles, living places)
const R56_ASSETS: StringName = &"r56_assets"  ## lane P (GG live, 29 Nov 15:47): assets, foreground and background elements and tiles improved, moved or changed in the other areas
const R56_TUTORIAL_DEFAULT: bool = false
const R56_GHOST_DEFAULT: bool = false
const R56_RECAP_DEFAULT: bool = false
const R56_BACKGROUNDS_DEFAULT: bool = false
const R56_ANIM_DEFAULT: bool = false
const R56_ASSETS_DEFAULT: bool = false


static func register_r56() -> void:
	add_toggle("WORLD", R56_TUTORIAL, "R56 TUTORIAL", "ON (Run 56): the starting tutorial as lesson screens: one new move per screen, a key cap for every step, the way on opens when you have done the move twice, a fall puts you back at once. OFF: Run 55's opening exactly", R56_TUTORIAL_DEFAULT)
	add_toggle("WORLD", R56_GHOST, "R56 GHOST", "ON (Run 56, needs R56 TUTORIAL): a pale silhouette shows the move at the spot for two lessons (the gap jump, the air attack). OFF: no ghost", R56_GHOST_DEFAULT)
	add_toggle("WORLD", R56_RECAP, "R56 RECAP", "ON (Run 56): a short stretch before the Sapheart asks for each taught move once, in order, with no enemy. OFF: none", R56_RECAP_DEFAULT)
	add_toggle("WORLD", R56_BACKGROUNDS, "R56 BACKGROUNDS", "ON (Run 56): the new painted bands and landmarks of home, the town, the yard and the Forest's lesson screens. OFF: Run 55's art", R56_BACKGROUNDS_DEFAULT)
	add_toggle("WORLD", R56_ANIM, "R56 FIRST-MINUTES ANIM", "ON (Run 56): the yard's post, sack and dummy answer a hit, the first enemies have clips of their own, people who stand still breathe, small things move in each place. OFF: Run 55", R56_ANIM_DEFAULT)
	add_toggle("WORLD", R56_ASSETS, "R56 ASSET POLISH", "ON (Run 56, your note of 29 Nov): props, foreground and background pieces and tiles improved, moved or changed in the Forest, the Snow and the Wasteland. OFF: Run 55", R56_ASSETS_DEFAULT)


## A row's saved value with its R56 default as the fallback (where it acts is R56Scope's job).
static func r56_row(id: StringName) -> bool:
	var fb: bool = false
	match id:
		R56_TUTORIAL: fb = R56_TUTORIAL_DEFAULT
		R56_GHOST: fb = R56_GHOST_DEFAULT
		R56_RECAP: fb = R56_RECAP_DEFAULT
		R56_BACKGROUNDS: fb = R56_BACKGROUNDS_DEFAULT
		R56_ANIM: fb = R56_ANIM_DEFAULT
		R56_ASSETS: fb = R56_ASSETS_DEFAULT
	return get_b(id, fb)
# R56 end
'''


def main() -> int:
    # 1. the rows start with register_r48(), right after Run 55's
    edit(F2, "\t# R55 end\n",
         "\t# R55 end\n\t# R56 begin\n\tregister_r56()  # Run 56 lead: the six R56 rows (the lesson format, the ghost, the recap, the painted backgrounds, "
         "the first minutes' animation, the asset polish), OFF until the meters and the lead's look, at the same startup call\n\t# R56 end\n")
    # 2. the rows themselves, after Run 55's block (the top-level `# R55 end`: the only one at column 0)
    edit(F2, "\treturn get_b(id, fb)\n# R55 end\n", "\treturn get_b(id, fb)\n# R55 end\n" + ROWS_BLOCK)
    # 3. (a) the space id: the lesson-format twin
    edit("game/fx/r31_places.gd", "\tvar twin: String = String(SWAPS[id])\n",
         "\tvar twin: String = String(SWAPS[id])\n\t# R56 begin\n\ttwin = R56Places.twin(id, twin)  # Run 56 lead: the lesson-format twin (home28 -> home56, "
         "training -> training56) while R56 TUTORIAL acts and that scene exists; else Run 31's twin, unchanged\n\t# R56 end\n")
    # 4. (b) ONE call per story room, after it has built its space
    call = ("\t# R56 begin\n\tR56Places.apply(self, \"%s\")  # Run 56 lead: the ONE first-minutes hook (lane B's bands, lane T's lessons, lane A's motion), "
            "after the space, the hero and the people are built; rows OFF = nothing is added\n\t# R56 end\n")
    edit("rooms/story/home28.gd", "\t\t_r30_look_spots()\n\t_play()\n", "\t\t_r30_look_spots()\n" + call % "home" + "\t_play()\n")
    edit("rooms/story/town.gd", "\t\t_r30_lines_f = 50\n\t\t_r30_talk()\n", "\t\t_r30_lines_f = 50\n\t\t_r30_talk()\n" + call % "town")
    edit("rooms/story/training.gd", "\t\tStoryInk.focus_open = Vector2(320.0, 220.0)\n\thero.input.set_lock(INPUT_LOCK, false)\n",
         "\t\tStoryInk.focus_open = Vector2(320.0, 220.0)\n\thero.input.set_lock(INPUT_LOCK, false)\n" + call % "training")
    # 5. (c) ONE call in the Forest's level
    edit("game/world/forest/forest_level.gd", "\tKit.earned.connect(_on_earned)\n",
         "\tKit.earned.connect(_on_earned)\n\t# R56 begin\n\tR56Places.apply_forest(self)  # Run 56 lead: the Forest's lesson spots (lane B's landmarks, lane T's first "
         "meetings, lane A's motion); rows OFF = nothing is added\n\t# R56 end\n")
    # 6. (d) lane P's room hook, beside Run 54's and Run 55's
    edit("game/world/r53/r53_overlay.gd", "\t# R55 end\n",
         "\t# R55 end\n\t# R56 begin\n\tR56Places.apply_room(room, area, id)  # Run 56 lead: lane P's asset polish for this room, only while R56Scope.assets()\n\t# R56 end\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

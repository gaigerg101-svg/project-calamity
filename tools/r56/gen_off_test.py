#!/usr/bin/env python3
"""Run 56 lead (step 0.8): writes tests/r56_off_test.gd from tests/r55_off_test.gd and pins the six R56 rows OFF in every earlier OFF proof
(r52_e_off_test, r52_w_off_test, r53_off_test, r54_off_test, r55_off_test) and in r52_e_data_test, at the site where each pins the R55 rows.
Every replacement is asserted to hit exactly ONE site (Run 22 lesson 1) unless a count is given.
New in Run 56: the proof also builds the starting tutorial's places (home, the town, the yard, the Forest's main layout) as the game builds them
(the scopes forced to the scene's own place, the story statics fresh) against a second baseline, tests/fixtures/r56/off_baseline_story.json.
Run once on main: python tools/r56/gen_off_test.py   (a second run fails its asserts: the pins are already there)
Record the baselines (lead only): CALAMITY_R56_WRITE_BASE=1 python tools/r56/suites.py r56_off_test
"""
from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ROWS = '[&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]'
PIN = ('\tF2Tunables.register_r56()  # Run 56 lead (Run 55 lesson 3): this proof is about the older rows; the R56 rows are pinned OFF here; tests/r56_off_test.gd is their proof\n'
       '\tfor r56_id: StringName in ' + ROWS + ':\n'
       '\t\tF2Tunables.set_value(r56_id, false)\n')


def rep(s: str, old: str, new: str, n: int = 1) -> str:
    assert s.count(old) == n, f"expected {n} site(s) of {old!r}, found {s.count(old)}"
    return s.replace(old, new)


def read(p: Path) -> str:
    with p.open("r", encoding="utf-8", newline="") as fh:
        s = fh.read()
    assert "\r\n" not in s, f"{p.name}: CRLF line ends"
    return s


def write(p: Path, s: str) -> None:
    with p.open("w", encoding="utf-8", newline="") as fh:
        fh.write(s)


STORY_TEST = '''

## New in Run 56: the starting tutorial's places, each built as the game builds it: the story statics fresh (as tests/r34_u_camera_test.gd and
## tests/r30_s_training_test.gd set them), the scopes forced to the scene's own place (R54Scope.place_of / R56Scope.place_of of its root script
## and scene path: a room under the test runner is not the current scene), the story rows registered at their shipped defaults. The Forest is
## built a second time here as the BEGIN route's Forest (Run 55's list builds it with no place). Baseline tests/fixtures/r56/off_baseline_story.json.
func test_story_rooms_off_equal_the_step0_baseline() -> void:
	_story_setup()
	var now: Dictionary = {}
	for p: String in STORY_ROOMS:
		var d: String = await _build(p, true)
		var d2: String = await _build(p, true)
		assert_str(d2.md5_text()).override_failure_message("%s builds differently twice with the rows OFF" % p).is_equal(d.md5_text())
		now[p] = {"md5": d.md5_text(), "nodes": d.count("\\n") + 1}
	assert_array(R56Places.log).override_failure_message("an R56 hook ran with every R56 row OFF: %s" % [R56Places.log]).is_empty()
	if OS.get_environment("CALAMITY_R56_WRITE_BASE") == "1":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_STORY.get_base_dir()))
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(BASE_STORY), FileAccess.WRITE)
		f.store_string(JSON.stringify(now, " ", true) + "\\n")
		f.close()
	assert_bool(FileAccess.file_exists(BASE_STORY)).is_true()
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE_STORY)) as Dictionary
	assert_int(base.size()).is_equal(STORY_ROOMS.size())
	for p: String in base.keys():
		assert_bool(now.has(p)).is_true()
		if now.has(p):
			assert_str(String((now[p] as Dictionary)["md5"])).override_failure_message("%s: the story room's tree changed with the rows OFF (%d nodes now, %d at the baseline)" % [p, int((now[p] as Dictionary)["nodes"]), int((base[p] as Dictionary)["nodes"])]).is_equal(String((base[p] as Dictionary)["md5"]))


func _story_setup() -> void:
	_story = true
	GameState.reset()
	Kit.reset_for_test()
	Loadout.reset_to_defaults()
	Story.headless_on = true
	Story.reset_for_test()
	Story.name_path = "user://tests/r56_off_story.cfg"
	Chain.chain_path = "user://tests/r56_off_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	R31Places.register_f2()
	for id: StringName in R56_ROWS:
		F2Tunables.set_value(id, false)
	_clear_story_nodes()
	# Run 21 lesson 4: the town adds its light rig and its no-glow pass only when no "light_rig" / "post_grade" node is in the tree; in the gate an
	# earlier suite's leftover is one (found at step 0 of Run 56, after r52_w_warm_test .. r55_off_test): held out of the group here, put back after
	for g: StringName in [&"light_rig", &"post_grade"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			print("r56_off_test: held a leftover out of group %s: %s" % [g, n.get_path()])
			n.remove_from_group(g)
			_aside.append([n, String(g)])


## What a story scene leaves on the root beside its own tree (the line boxes, the watch): cleared before and after every build (Run 21 lesson 4).
func _clear_story_nodes() -> void:
	for n: Node in get_tree().root.find_children("StoryLine_*", "", true, false):
		n.free()
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	StoryLines.current = null
	StoryLines.walked.clear()


## The scopes a story room reads, as they read when that room is the current scene.
static func _place(r: Node, path: String) -> void:
	var sp: String = (r.get_script() as Script).resource_path if r.get_script() != null else ""
	R53Scope.force = 2 if sp in R53Scope.BEGIN_SCRIPTS else 0
	R54Scope.force = R54Scope.place_of(sp, path)
	R55Scope.force = -1
	R56Scope.force_place = R56Scope.place_of(sp, path)
'''


def gen_off() -> None:
    s = read(ROOT / "tests/r55_off_test.gd")
    s = rep(s, "extends GdUnitTestSuite\n## Run 55 lead (step 0 item 8,",
            "extends GdUnitTestSuite\n"
            "## Run 56 lead (step 0.8, the OFF proof for lanes T, B, A, P): with the six R56 rows OFF and every older row at its shipped default (the R55\n"
            "## rows as Run 55 shipped them), each room dumps the same tree as recorded at step 0 of Run 56 on main (= v3-r55-final + the lead's OFF-only\n"
            "## hooks), and so do the starting tutorial's places (home, the town, the yard, the BEGIN route's Forest: new in Run 56, built as the game\n"
            "## builds them); the Hall (the finale scene, its scopes forced to the finale) dumps the same tree with EVERY R56 row ON, no R56 scope acts\n"
            "## there and no R56 hook is called. Baselines tests/fixtures/r56/off_baseline.json + off_baseline_story.json; to record (lead only):\n"
            "## CALAMITY_R56_WRITE_BASE=1. Generated by tools/r56/gen_off_test.py. Below: Run 55's header.\n"
            "## Run 55 lead (step 0 item 8,")
    s = rep(s, "to record (lead only): CALAMITY_R55_WRITE_BASE=1. Below: Run 54's header.", "to record (lead only, that run): CALAMITY_R55_WRITE_BASE=1. Below: Run 54's header.")
    s = rep(s, 'const BASE: String = "res://tests/fixtures/r55/off_baseline.json"',
            'const BASE: String = "res://tests/fixtures/r56/off_baseline.json"\n'
            'const BASE_STORY: String = "res://tests/fixtures/r56/off_baseline_story.json"')
    s = rep(s, '\t"res://rooms/boss/forest_boss.tscn"]\n',
            '\t"res://rooms/boss/forest_boss.tscn"]\n'
            'const STORY_ROOMS: Array[String] = ["res://rooms/story/home28.tscn", "res://rooms/story/town.tscn", "res://rooms/story/training.tscn",\n'
            '\t"res://rooms/forest/forest.tscn"]  ## Run 56: the starting tutorial (R56Scope.FIRST10), each as the game builds it\n')
    s = rep(s, 'const R55_ROWS: Array[StringName] = [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]\n',
            "const R56_ROWS: Array[StringName] = " + ROWS + "\n")
    s = rep(s, "var _saved: Array = []\n", "var _saved: Array = []\nvar _story: bool = false\n"
            "var _aside: Array = []  ## [node, group]: an earlier suite's leftovers held out of the whole-tree groups a story room asks\n"
            "static var _loose: bool = false  ## a story room's dump: its picture layers (Art_*) follow the camera, the yard's dummy swings: no positions\n")
    s = rep(s, "\tvar pos: String = \"\"\n\tif n is Node2D and not moving:\n",
            "\tmoving = moving or (_loose and (nm.begins_with(\"Art_\") or nm == \"DummyPivot\"))\n\tvar pos: String = \"\"\n\tif n is Node2D and not moving:\n")
    s = rep(s, "\tF2Tunables.register_r54()  # the R54 rows stay at their shipped defaults\n\tF2Tunables.register_r55()\n\tfor id: StringName in R55_ROWS:\n\t\tF2Tunables.set_value(id, false)\n",
            "\tF2Tunables.register_r54()  # the R54 and R55 rows stay at their shipped defaults\n\tF2Tunables.register_r55()\n\tF2Tunables.register_r56()\n"
            "\tfor id: StringName in R56_ROWS:\n\t\tF2Tunables.set_value(id, false)\n")
    # before_test: the R56 statics fresh (the capped hook log is cleared: Run 21 lesson 4)
    s = rep(s, "\tR55Scope.force = -1\n\tHeroHud.enabled = false\n",
            "\tR55Scope.force = -1\n\tR56Scope.force_place = \"-\"\n\tR56Places.log.clear()\n\t_story = false\n\tHeroHud.enabled = false\n")
    # after_test: free the room first (even after a failed assert), then restore every static
    s = rep(s, "\tR55Scope.force = -1\n\tF2Tunables.end_test()\n",
            "\tR55Scope.force = -1\n\tR56Scope.force_place = \"-\"\n\tR56Places.log.clear()\n"
            "\tif _story:\n"
            "\t\t_clear_story_nodes()\n"
            "\t\tfor a: StringName in InputSampler.ACTIONS:\n"
            "\t\t\tInput.action_release(a)\n"
            "\t\tChain.leave()\n"
            "\t\tChain.scene_handler = Callable()\n"
            "\t\tChain.chain_path = \"user://chain.cfg\"\n"
            "\t\tStory.scene_handler = Callable()\n"
            "\t\tStory.reset_for_test()\n"
            "\t\tStory.headless_on = false\n"
            "\t\tStory.name_path = \"user://story.cfg\"\n"
            "\t\tKit.reset_for_test()\n"
            "\t\tLoadout.reset_to_defaults()\n"
            "\t\tGameState.reset()\n"
            "\t\t_story = false\n"
            "\tfor a: Array in _aside:\n"
            "\t\tif is_instance_valid(a[0]):\n"
            "\t\t\t(a[0] as Node).add_to_group(StringName(a[1]))\n"
            "\t_aside.clear()\n"
            "\t_loose = false\n"
            "\tF2Tunables.end_test()\n")
    # _build: a story room gets its own place's scopes before its _ready, and its root leftovers are cleared after
    s = rep(s, "func _build(path: String) -> String:\n\tseed(1)\n\t_room = (load(path) as PackedScene).instantiate()\n\tadd_child(_room)\n",
            "func _build(path: String, story: bool = false) -> String:\n\tseed(1)\n\t_room = (load(path) as PackedScene).instantiate()\n"
            "\t_loose = story\n\tif story:\n\t\t_clear_story_nodes()\n\t\t_place(_room, path)\n\tadd_child(_room)\n")
    s = rep(s, "\t_room.free()\n\t_room = null\n\treturn \"\\n\".join(out)\n",
            "\t_room.free()\n\t_room = null\n"
            "\t_loose = false\n\tif story:\n\t\t_clear_story_nodes()\n\t\tR53Scope.force = -1\n\t\tR54Scope.force = -1\n\t\tR56Scope.force_place = \"-\"\n"
            "\treturn \"\\n\".join(out)\n")
    # Run 55's literal newlines inside two string literals -> "\n" (same string)
    s = rep(s, 'df.store_string("\n".join(out))', 'df.store_string("\\n".join(out))')
    s = rep(s, 'for ln: String in d.split("\n"):', 'for ln: String in d.split("\\n"):')
    s = rep(s, 'return "\n".join(keep)', 'return "\\n".join(keep)')
    s = rep(s, 'if OS.get_environment("CALAMITY_R55_WRITE_BASE") == "1":', 'if OS.get_environment("CALAMITY_R56_WRITE_BASE") == "1":')
    s = rep(s, "CALAMITY_R55_DUMP", "CALAMITY_R56_DUMP", 2)
    a = s.index("func test_hall_identical_with_every_r55_row_on() -> void:")
    b = s.index("## The Hall's tree without what moves on its own")
    assert s.count("func test_hall_identical_with_every_r55_row_on() -> void:") == 1 and a < b
    hall = ('func test_hall_identical_with_every_r56_row_on() -> void:\n'
            '\tR54Scope.force = 4  # the Hall as the game builds it (a room under the test runner is not the current scene): the finale\n'
            '\tvar off: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tvar off2: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tassert_str(off2.md5_text()).override_failure_message("the Hall builds differently twice with the rows OFF").is_equal(off.md5_text())\n'
            '\tfor id: StringName in R56_ROWS:\n'
            '\t\tF2Tunables.set_value(id, true)\n'
            '\tassert_bool(R56Scope.finale()).is_true()\n'
            '\tfor acts: bool in [R56Scope.tutorial(), R56Scope.ghost(), R56Scope.recap(), R56Scope.backgrounds(), R56Scope.anim(), R56Scope.assets()]:\n'
            '\t\tassert_bool(acts).override_failure_message("an R56 scope acts in the finale with its row ON").is_false()\n'
            '\tvar on: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))\n'
            '\tassert_array(R56Places.log).override_failure_message("an R56 hook ran in the Hall: %s" % [R56Places.log]).is_empty()\n'
            '\tassert_int(on.count("\\n")).is_equal(off.count("\\n"))\n'
            '\tassert_str(on.md5_text()).override_failure_message("the Hall\'s tree changed with the R56 rows ON (no R56 row may act in the finale)").is_equal(off.md5_text())\n'
            '\tR54Scope.force = -1\n'
            '\n\n')
    s = s[:a] + hall + s[b:]
    # the Run 55 room test: no R56 hook may run with the rows OFF either
    s = rep(s, "\t\tnow[p] = {\"md5\": d.md5_text(), \"nodes\": d.count(\"\\n\") + 1}\n\tif OS.get_environment",
            "\t\tnow[p] = {\"md5\": d.md5_text(), \"nodes\": d.count(\"\\n\") + 1}\n"
            "\tassert_array(R56Places.log).override_failure_message(\"an R56 hook ran with every R56 row OFF: %s\" % [R56Places.log]).is_empty()\n"
            "\tif OS.get_environment")
    s = s.rstrip("\n") + "\n" + STORY_TEST
    assert "in R55_ROWS" not in s and "CALAMITY_R55_WRITE_BASE\") ==" not in s
    write(ROOT / "tests/r56_off_test.gd", s)


def pin(name: str, after: str) -> None:
    p = ROOT / "tests" / name
    s = read(p)
    assert "register_r56" not in s, f"{name}: already pinned"
    write(p, rep(s, after, after + PIN))


if __name__ == "__main__":
    gen_off()
    r55_site = "\t\tF2Tunables.set_value(r55_id, false)\n"
    for nm in ["r52_e_off_test.gd", "r52_w_off_test.gd", "r53_off_test.gd", "r54_off_test.gd", "r52_e_data_test.gd"]:
        pin(nm, r55_site)
    pin("r55_off_test.gd", "\tF2Tunables.register_r55()\n\tfor id: StringName in R55_ROWS:\n\t\tF2Tunables.set_value(id, false)\n")
    print("wrote tests/r56_off_test.gd; pinned the R56 rows OFF in r52_e_off_test, r52_w_off_test, r53_off_test, r54_off_test, r55_off_test, r52_e_data_test")

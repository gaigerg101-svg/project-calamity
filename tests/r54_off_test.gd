extends GdUnitTestSuite
## Run 54 lead (step 0 item 8, the OFF proof for lanes Q, M, B): with the eight R54 rows OFF and every older row at its shipped default (the R53
## rows ON in the Snow), each room dumps the same tree as recorded at step 0 of Run 54 on main (= v3-r53-final + the lead's OFF-only hooks); the
## Hall (the finale scene) dumps the same tree with every R54 row ON except R54 BOSS FIXES, and with R54 BOSS FIXES ON too unless lane B lists the
## Hall hunk in HALL_BOSS_FIX_HUNKS. Positions of things that move on their own (cameras, parallax bands and what hangs under them) are not
## compared (seed item 1: the camera / parallax of a room built after r52_w_warm_test sits elsewhere). Baseline tests/fixtures/r54/off_baseline.json;
## to record (lead only): CALAMITY_R54_WRITE_BASE=1. Below: Run 53's header.
## Run 53 lead (step 0 item 7, the OFF proof for lanes F, V, A; Run 52's method: structural, fresh-session statics, normalised auto names): with
## the six R53 rows OFF (the R52 rows at their shipped defaults), each room an R53 lane may touch dumps the same tree as recorded at step 0 of
## Run 53 on main (= v3-r52-final + the lead's OFF-only hooks). REDTEAM 1: the Hall (the finale scene) with EVERY R53 row ON dumps the same tree
## as with them OFF. Baseline tests/fixtures/r53/off_baseline.json; to record (lead only): CALAMITY_R54_WRITE_BASE=1. A lane adds a room only
## with its baseline recorded on main first (ask the lead).

const BASE: String = "res://tests/fixtures/r54/off_baseline.json"
const R53_ROWS: Array[StringName] = [&"r53_flow", &"r53_flow_begin", &"r53_look", &"r53_look_begin", &"r53_audio", &"r53_world_anim"]
const ROOMS: Array[String] = ["res://rooms/snow/trail.tscn", "res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn",
	"res://rooms/snow/join.tscn", "res://rooms/forest/forest.tscn", "res://rooms/forest/deep.tscn", "res://rooms/wasteland/place44.tscn",
	"res://rooms/boss/forest_boss.tscn"]
const R54_ROWS: Array[StringName] = [&"r54_fixes", &"r54_move_fixes", &"r54_move_assists", &"r54_gameplay", &"r54_boss_fixes", &"r54_boss_polish", &"r54_ui", &"r54_begin", &"r54_enemies"]
## Lane B: one line per Hall hunk behind R54 BOSS FIXES that changes the Hall's tree ("file: what"). Empty = the Hall is identical with the row ON too.
const HALL_BOSS_FIX_HUNKS: Array[String] = []
## For the record (no test reads it): the R54 BOSS FIXES hunks that ACT in the finale without changing its tree (the proof above still demands an
## identical tree with the row ON).
const HALL_FIXES_SAME_TREE: Array[String] = [
	"game/bosses/desire_crawl.gd: _spit's glow mark at the glob's true landing (spit_mark_x), the glob untouched (lane B, B4)",
	"game/hero/hero_combat.gd: _catch_input_cancels: F (a parry press) ends the perfect catch's riposte-ready hold like move / jump / attack / dash (lane M, M6: R54Scope.hall() and R54Scope.boss_fixes() in the finale)",
]
var _room: Node = null
var _saved: Array = []
static var _AUTO: RegEx = RegEx.create_from_string("@([A-Za-z0-9_]+)@[0-9]+")


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.register_r53()
	F2Tunables.register_r54()
	for id: StringName in R54_ROWS:
		F2Tunables.set_value(id, false)
	F2Tunables.register_r55()  # Run 55 lead (LEARNED 5): this proof is about the older rows; the R55 rows are pinned OFF here; tests/r55_off_test.gd is their proof
	for r55_id: StringName in [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]:
		F2Tunables.set_value(r55_id, false)
	F2Tunables.register_r56()  # Run 56 lead (Run 55 lesson 3): this proof is about the older rows; the R56 rows are pinned OFF here; tests/r56_off_test.gd is their proof
	for r56_id: StringName in [&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]:
		F2Tunables.set_value(r56_id, false)
	R57Scope.register_f2()  # Run 57 lead (Run 55 lesson 3): this proof is about the older rows; the R57 rows are pinned OFF here; tests/r57_off_test.gd is their proof
	R57Scope.register_story()
	for r57_id: StringName in [&"r57_boss", &"r57_no_fall", &"r57_moonshot", &"r57_lines"]:
		F2Tunables.set_value(r57_id, false)
	R58Scope.register_f2()  # Run 58 lead (Run 55 lesson 3): this proof is about the older rows; the R58 rows are pinned OFF here; tests/r58_off_test.gd is their proof
	R58Ridge.register_f2()  # R58: the Ridge row is ON by default since Build 1 (MIGRATIONS[21]): pinned OFF with the other R58 rows
	for r58_id: StringName in [&"r58_tutorial", &"r58_boss_std", &"r58_flow", &"r58_ridge"]:
		F2Tunables.set_value(r58_id, false)
	# R58 begin: the seven old rows ON by default since Run 58 (MIGRATIONS[21]) are pinned OFF here (Run 54 lesson 4): this proof is about the older OFF side
	for r58_old: StringName in [&"r55_world_art", &"r26c_yard_sky", &"r52_forest_enemies", &"r55_begin", &"r52_forest_rooms", &"r54_begin", &"r53_flow_begin"]:
		F2Tunables.set_value(r58_old, false)
	# R58 end
	# R59 begin: the six R59 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r59_off_test.gd is their proof
	R59Scope.register_f2()
	for r59_id: StringName in R59Scope.ROWS:
		F2Tunables.set_value(r59_id, false)
	# R59 end
	# R60 begin: the six R60 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r60_off_test.gd is their proof
	R60Scope.register_f2()
	for r60_id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(r60_id, false)
	# R60 end
	# R61 begin: the eight R61 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r61_off_test.gd is their proof
	R61Scope.register_f2()
	for r61_id: StringName in R61Scope.ROWS:
		F2Tunables.set_value(r61_id, false)
	# R61 end
	# R62 begin: the seven R62 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r62_off_test.gd is their proof
	R62Scope.register_f2()
	for r62_id: StringName in R62Scope.ROWS:
		F2Tunables.set_value(r62_id, false)
	# R62 end
	# R63 begin: the twelve R63 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r63_off_test.gd is their proof
	R63Scope.register_f2()
	for r63_id: StringName in R63Scope.ROWS:
		F2Tunables.set_value(r63_id, false)
	# R63 end
	# R64 begin: the two R64 rows pinned OFF (Run 55 lesson 3): this proof is about the older rows; tests/r64_off_test.gd is their proof
	R64Scope.register_f2()
	for r64_id: StringName in R64Scope.ROWS:
		F2Tunables.set_value(r64_id, false)
	# R64 end
	R53Scope.force = -1
	R54Scope.force = -1
	HeroHud.enabled = false
	# a room's tree depends on session statics earlier suites set (a cache taken, an enemy put down, the entry point, a seal opened):
	# the gate runs many suites per process, so the proof builds each room from a fresh session and restores the statics after
	_saved = [IchorCache.taken.duplicate(), ForestRoom.killed.duplicate(), SnowRoom.killed.duplicate(), SnowRoom.entry, DashBurl.taken.duplicate(), SnowSeal.opened]
	IchorCache.taken.clear()
	ForestRoom.killed.clear()
	SnowRoom.killed.clear()
	SnowRoom.entry = Vector2.INF
	DashBurl.taken.clear()
	SnowSeal.opened = false
	# the gate's shard 1 (Run 53 lead): r52_w_warm_test, run just before, left warm / kit / route state that added one node to every room built
	# after it; clear what that suite clears, so the proof reads the room, not the suite order
	JoinInk.forget()
	SnowRoom.reset_for_test()
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoute.leaving = false
	RoomWarm.log.clear()


func after_test() -> void:
	if not _saved.is_empty():
		IchorCache.taken = _saved[0]
		ForestRoom.killed = _saved[1]
		SnowRoom.killed = _saved[2]
		SnowRoom.entry = _saved[3]
		DashBurl.taken = _saved[4]
		SnowSeal.opened = _saved[5]
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	HeroHud.enabled = true
	R53Scope.force = -1
	R54Scope.force = -1
	F2Tunables.end_test()


static func _skip(n: Node) -> bool:
	if n is Light2D:  # Run 53 lead (the gate's shard 1): every light, not only Run 42's PL_ ones: place / spore / glow lights sit where the camera and their timers put them, and one more appears after r52_w_warm_test ran first
		return true
	if n is Light2D and String(n.name).begins_with("PL_"):  # Run 42 place lights are added on a timer: in or out of the two-tick window (flaky 1 in 3)
		return true
	return n is CharacterBody2D or n is RigidBody2D or n is GPUParticles2D or n is CPUParticles2D or n.is_in_group(&"enemies") or n is Hero


static func _res(n: Node) -> String:
	var parts: PackedStringArray = []
	if n.scene_file_path != "":
		parts.append(n.scene_file_path)
	var s: Variant = n.get_script()
	if s is Script:
		parts.append((s as Script).resource_path)
	if n is Sprite2D and (n as Sprite2D).texture != null:
		parts.append((n as Sprite2D).texture.resource_path)
	return ",".join(parts)


static func _dump(root: Node, n: Node, out: PackedStringArray, moving: bool = false) -> void:
	if _skip(n):
		return
	# seed item 1 (Run 53 NEXT 8), found at step 0: the rooms' own parallax bands ("Band_*" in the Snow / Wasteland, "Layer_*" in the Forest) sit at
	# the current camera's screen centre; a room built after r52_w_warm_test in the same process has a current camera two frames in, a room built
	# first has none: the same nodes at another offset. A band's place is the camera's, not the room's: it is dumped without positions.
	var nm: String = String(n.name)
	moving = moving or n is Camera2D or n is ParallaxBackground or n is ParallaxLayer or n is Parallax2D or n is CanvasLayer or nm.begins_with("Band_") or nm.begins_with("Layer_") or nm == "SnowFall" or nm == "NearFlakes"  # + the camera-following weather layers
	var pos: String = ""
	if n is Node2D and not moving:
		var p: Vector2 = (n as Node2D).global_position
		pos = "%d,%d" % [roundi(p.x), roundi(p.y)]
	out.append("%s|%s|%s|%s" % [_AUTO.sub(String(root.get_path_to(n)), "@$1@", true), n.get_class(), pos, _res(n)])  # Godot's auto names (@ColorRect@393) carry a global counter: another suite first changes them (W found it)
	for c: Node in n.get_children():
		_dump(root, c, out, moving)


func _build(path: String) -> String:
	seed(1)
	_room = (load(path) as PackedScene).instantiate()
	add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame  # Run 53 lead: and two drawn frames, so the camera and the parallax have run once in every suite order (run first in a
	await get_tree().process_frame  # process the room was dumped before its first _process; after r52_w_warm_test, after it: the gate's shard 1)
	var out: PackedStringArray = []
	_dump(_room, _room, out)
	if OS.get_environment("CALAMITY_R54_DUMP") != "":
		var df: FileAccess = FileAccess.open(OS.get_environment("CALAMITY_R54_DUMP") + "/" + path.get_file() + ".txt", FileAccess.WRITE)
		df.store_string("
".join(out))
		df.close()
	_room.free()
	_room = null
	return "\n".join(out)


func test_rooms_off_equal_the_step0_baseline() -> void:
	var now: Dictionary = {}
	for p: String in ROOMS:
		var d: String = await _build(p)
		now[p] = {"md5": d.md5_text(), "nodes": d.count("\n") + 1}
	if OS.get_environment("CALAMITY_R54_WRITE_BASE") == "1":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE.get_base_dir()))
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(BASE), FileAccess.WRITE)
		f.store_string(JSON.stringify(now, " ", true) + "\n")
		f.close()
	assert_bool(FileAccess.file_exists(BASE)).is_true()
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE)) as Dictionary
	for p: String in base.keys():
		assert_bool(now.has(p)).is_true()
		if now.has(p):
			assert_str(String((now[p] as Dictionary)["md5"])).override_failure_message("%s: the room's tree changed with the rows OFF (%d nodes now, %d at the baseline)" % [p, int((now[p] as Dictionary)["nodes"]), int((base[p] as Dictionary)["nodes"])]).is_equal(String((base[p] as Dictionary)["md5"]))


func test_hall_identical_with_every_r54_row_on() -> void:
	var off: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	var off2: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	if OS.get_environment("CALAMITY_R54_DUMP") != "":
		for pair: Array in [["off", off], ["off2", off2]]:
			var df: FileAccess = FileAccess.open(OS.get_environment("CALAMITY_R54_DUMP") + "/hall_" + String(pair[0]) + ".txt", FileAccess.WRITE)
			df.store_string(String(pair[1]))
			df.close()
	assert_str(off2.md5_text()).override_failure_message("the Hall builds differently twice with the rows OFF").is_equal(off.md5_text())
	for id: StringName in R53_ROWS:
		F2Tunables.set_value(id, true)
	for id: StringName in R54_ROWS:
		F2Tunables.set_value(id, id != &"r54_boss_fixes")
	var on: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	assert_int(on.count("
")).is_equal(off.count("
"))
	assert_str(on.md5_text()).override_failure_message("the Hall's tree changed with the R54 rows ON (only R54 BOSS FIXES may act in the finale)").is_equal(off.md5_text())
	F2Tunables.set_value(&"r54_boss_fixes", true)
	var fx: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	if HALL_BOSS_FIX_HUNKS.is_empty():
		assert_str(fx.md5_text()).override_failure_message("the Hall's tree changed with R54 BOSS FIXES ON and no hunk is listed in HALL_BOSS_FIX_HUNKS").is_equal(off.md5_text())
	else:
		print("R54 OFF PROOF: the Hall with R54 BOSS FIXES ON: %d lines (OFF %d); listed hunks: %s" % [fx.count("
") + 1, off.count("
") + 1, ", ".join(HALL_BOSS_FIX_HUNKS)])


## The Hall's tree without what moves on its own between two builds of the same scene (landing dust under Effects, the parallax bands'
## scroll positions): the nodes, their classes and resources, never their positions.
static func _hall_shape(d: String) -> String:
	var keep: PackedStringArray = []
	for ln: String in d.split("
"):
		if ln.begins_with("Effects/"):
			continue
		var f: PackedStringArray = ln.split("|")
		if f.size() >= 4:
			keep.append("%s|%s|%s" % [f[0], f[1], f[3]])
	return "
".join(keep)

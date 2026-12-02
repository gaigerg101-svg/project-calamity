extends GdUnitTestSuite
## Run 52 lead (step 0, OFF proof for lane W; REDTEAM 6: structural, not pixels): with F2 WORLD > R52 SNOW ROOMS and R52 FOREST ROOMS OFF, each room
## lane W may touch, built as the game builds it (instantiated, in the tree, two physics ticks, seed(1)), dumps the same tree as recorded at step 0
## of Run 52 on main (= v3-r51-final plus the lead's OFF-only hooks): every node's path, class, rounded position and scene / texture / script
## resource path. Moving things (enemies, the hero, bodies, particles) are skipped. Baseline tests/fixtures/r52/w_off_baseline.json;
## to record (lead only, once): CALAMITY_R52_WRITE_BASE=1. Lane W adds a room to ROOMS only with its baseline recorded on main first.

const BASE: String = "res://tests/fixtures/r52/w_off_baseline.json"
const ROOMS: Array[String] = ["res://rooms/snow/trail.tscn", "res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn",
	"res://rooms/snow/join.tscn", "res://rooms/forest/forest.tscn", "res://rooms/forest/deep.tscn"]
var _room: Node = null
var _saved: Array = []
static var _AUTO: RegEx = RegEx.create_from_string("@([A-Za-z0-9_]+)@[0-9]+")


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, false)
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, false)
	F2Tunables.set_value(F2Tunables.R52_FOREST_ENEMIES, false)
	F2Tunables.register_r53()  # Run 53 lanes A + V: this proof is Run 52's OFF tree: the R53 rows that add nodes to a Snow room pinned OFF
	F2Tunables.register_r54()  # Run 54 lead: this proof is about the older rows; the R54 rows (ON by default since Build 1: the pit plugs add nodes to a Snow room) are pinned OFF here; tests/r54_off_test.gd is their proof
	for r54_id: StringName in [&"r54_fixes", &"r54_move_fixes", &"r54_move_assists", &"r54_gameplay", &"r54_boss_fixes", &"r54_boss_polish", &"r54_ui", &"r54_begin", &"r54_enemies"]:
		F2Tunables.set_value(r54_id, false)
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
	F2Tunables.set_value(F2Tunables.R53_AUDIO, false)
	F2Tunables.set_value(F2Tunables.R53_WORLD_ANIM, false)
	F2Tunables.set_value(F2Tunables.R53_LOOK, false)
	F2Tunables.set_value(F2Tunables.R53_LOOK_BEGIN, false)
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
	# Run 54 lead (seed item 1): the parallax bands ("Band_*", "Layer_*") and the camera-following weather layers sit at the current camera's screen
	# centre; a room built after r52_w_warm_test in the same process has a current camera two frames in, a room built first has none. A band's
	# place is the camera's, not the room's: those subtrees (and cameras, parallax nodes, CanvasLayers) are dumped without positions.
	var nm: String = String(n.name)
	moving = moving or n is Camera2D or n is ParallaxBackground or n is ParallaxLayer or n is Parallax2D or n is CanvasLayer or nm.begins_with("Band_") or nm.begins_with("Layer_") or nm == "SnowFall" or nm == "NearFlakes"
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
	if OS.get_environment("CALAMITY_R52_DUMP") != "":
		var df: FileAccess = FileAccess.open(OS.get_environment("CALAMITY_R52_DUMP") + "/" + path.get_file() + ".txt", FileAccess.WRITE)
		df.store_string("
".join(out))
		df.close()
	_room.free()
	_room = null
	return "\n".join(out)


func test_rooms_off_equal_the_run51_baseline() -> void:
	var now: Dictionary = {}
	for p: String in ROOMS:
		var d: String = await _build(p)
		now[p] = {"md5": d.md5_text(), "nodes": d.count("\n") + 1}
	if OS.get_environment("CALAMITY_R52_WRITE_BASE") == "1":
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(BASE), FileAccess.WRITE)
		f.store_string(JSON.stringify(now, " ", true) + "\n")
		f.close()
	assert_bool(FileAccess.file_exists(BASE)).is_true()
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BASE)) as Dictionary
	for p: String in base.keys():
		assert_bool(now.has(p)).is_true()
		if now.has(p):
			assert_str(String((now[p] as Dictionary)["md5"])).override_failure_message("%s: the room's tree changed with the rows OFF (%d nodes now, %d at the baseline)" % [p, int((now[p] as Dictionary)["nodes"]), int((base[p] as Dictionary)["nodes"])]).is_equal(String((base[p] as Dictionary)["md5"]))

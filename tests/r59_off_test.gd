extends GdUnitTestSuite
## Run 59 lead (step 0, the OFF proof for lanes T, Y, F, H): with the six R59 rows OFF and every older row at its shipped default (the R58
## rows as Run 58 shipped them: the tutorial, the flow, the boss standard and the ridge ON), each place dumps the same tree as recorded at
## step 0 of Run 59 on main (= v3-r58-final + the lead's OFF-only wiring): Run 58's rooms, the story places, and new in Run 59 the route's
## first scenes (the title and Run 58's yard, rooms/story/tutorial58, built as the game builds them); the Hall (the finale) dumps the same
## tree with EVERY R59 row ON and tutorial() / fades() / final_boss() never act in the finale. The six rows exist, default OFF, and each
## R59Scope function follows its own row only. What the camera places is never compared. Baselines tests/fixtures/r59/off_baseline.json +
## off_baseline_story.json; to record (lead only): CALAMITY_R59_WRITE_BASE=1. Generated from tests/r58_off_test.gd by the lead's helper.

const BASE: String = "res://tests/fixtures/r59/off_baseline.json"
const BASE_STORY: String = "res://tests/fixtures/r59/off_baseline_story.json"
const EYE: String = "res://rooms/boss/wasteland_eye.tscn"  ## Run 57: the Eye's arena (lane W swaps it in EyeArena.take())
const ROOMS: Array[String] = ["res://rooms/snow/trail.tscn", "res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn",
	"res://rooms/snow/join.tscn", "res://rooms/forest/forest.tscn", "res://rooms/forest/deep.tscn", "res://rooms/wasteland/place44.tscn",
	"res://rooms/boss/forest_boss.tscn", EYE, "res://rooms/snow/boss46/arena46.tscn", R57Scope.BOSS_SCENE, "res://rooms/showcase/title.tscn"]  ## Run 58: + Rimefang's den, the new Wasteland arena; Run 59: + the title (the route's first scene)
const STORY_ROOMS: Array[String] = ["res://rooms/story/home28.tscn", "res://rooms/story/town.tscn", "res://rooms/story/training.tscn",
	"res://rooms/forest/forest.tscn", "res://rooms/story/road.tscn", "res://rooms/story/awakening29.tscn", "res://rooms/story/street.tscn",
	"res://rooms/story/evening.tscn", "res://rooms/story/card.tscn", "res://rooms/story/tutorial58/tutorial58.tscn"]  ## Run 56: the starting tutorial; Run 57: + the road and the awakening; Run 58: + the street (the spar), the evening, the card to Cairnspire
const R59_ROWS: Array[StringName] = R59Scope.ROWS
var _room: Node = null
var _saved: Array = []
var _story: bool = false
var _eye_keep: Array = []
var _aside: Array = []  ## [node, group]: an earlier suite's leftovers held out of the whole-tree groups a story room asks
static var _loose: bool = false  ## a story room's dump: its picture layers (Art_*) follow the camera, the yard's dummy swings: no positions
static var _AUTO: RegEx = RegEx.create_from_string("@([A-Za-z0-9_]+)@[0-9]+")


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.register_r53()
	F2Tunables.register_r54()  # the R54 and R55 rows stay at their shipped defaults
	F2Tunables.register_r55()
	F2Tunables.register_r56()  # the R56 rows stay at their shipped defaults
	R57Scope.register_f2()  # the R57 rows stay at their shipped defaults
	R57Scope.register_story()
	R58Scope.register_f2(); R58Ridge.register_f2()  # the R58 rows stay at their shipped defaults (ON since Run 58)
	R59Scope.register_f2()
	for id: StringName in R59_ROWS:
		F2Tunables.set_value(id, false)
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
	R57Scope.force_arena = -1
	_eye_keep = [EyeArena.result_memory, EyeArena.passed, EyeArena.log.duplicate()]
	EyeArena.result_memory = &""
	EyeArena.passed = false
	EyeArena.log.clear()
	R53Scope.force = -1
	R54Scope.force = -1
	R55Scope.force = -1
	R56Scope.force_place = "-"
	_story = false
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
	R55Scope.force = -1
	R56Scope.force_place = "-"
	R57Scope.force_arena = -1
	if not _eye_keep.is_empty():
		EyeArena.result_memory = _eye_keep[0]
		EyeArena.passed = _eye_keep[1]
		EyeArena.log.assign(_eye_keep[2])
		_eye_keep = []
	if _story:
		_clear_story_nodes()
		for a: StringName in InputSampler.ACTIONS:
			Input.action_release(a)
		Chain.leave()
		Chain.scene_handler = Callable()
		Chain.chain_path = "user://chain.cfg"
		Story.scene_handler = Callable()
		Story.reset_for_test()
		Story.headless_on = false
		Story.name_path = "user://story.cfg"
		Kit.reset_for_test()
		Loadout.reset_to_defaults()
		GameState.reset()
		_story = false
	for a: Array in _aside:
		if is_instance_valid(a[0]):
			(a[0] as Node).add_to_group(StringName(a[1]))
	_aside.clear()
	_loose = false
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
	if _loose and nm.begins_with("FX_"):
		return
	moving = moving or (_loose and (nm.begins_with("Art_") or nm == "DummyPivot" or nm == "Next" or nm.begins_with("Target_")))  # Run 59: the yard's plate arrows ("Next") bob and its straw targets sway on the clock
	var pos: String = ""
	if n is Node2D and not moving:
		var p: Vector2 = (n as Node2D).global_position
		pos = "%d,%d" % [roundi(p.x), roundi(p.y)]
	out.append("%s|%s|%s|%s" % [_AUTO.sub(String(root.get_path_to(n)), "@$1@", true), n.get_class(), pos, _res(n)])  # Godot's auto names (@ColorRect@393) carry a global counter: another suite first changes them (W found it)
	for c: Node in n.get_children():
		_dump(root, c, out, moving)


func _build(path: String, story: bool = false) -> String:
	seed(1)
	if path == R57Scope.BOSS_SCENE:  # Run 58: the new Wasteland arena as the game builds it (R57Scope.in_arena() reads the current scene)
		R57Scope.force_arena = 1
		R55Scope.force = 2
	_room = (load(path) as PackedScene).instantiate()
	_loose = story
	if story:
		_clear_story_nodes()
		_place(_room, path)
	add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame  # Run 53 lead: and two drawn frames, so the camera and the parallax have run once in every suite order (run first in a
	await get_tree().process_frame  # process the room was dumped before its first _process; after r52_w_warm_test, after it: the gate's shard 1)
	var out: PackedStringArray = []
	_dump(_room, _room, out)
	if OS.get_environment("CALAMITY_R59_DUMP") != "":
		var df: FileAccess = FileAccess.open(OS.get_environment("CALAMITY_R59_DUMP") + "/" + path.get_file() + ".txt", FileAccess.WRITE)
		df.store_string("\n".join(out))
		df.close()
	_room.free()
	_room = null
	_loose = false
	if path == R57Scope.BOSS_SCENE:
		R57Scope.force_arena = -1
		R55Scope.force = -1
	if story:
		_clear_story_nodes()
		R53Scope.force = -1
		R54Scope.force = -1
		R56Scope.force_place = "-"
	return "\n".join(out)


func test_rooms_off_equal_the_step0_baseline() -> void:
	var now: Dictionary = {}
	for p: String in ROOMS:
		var d: String = await _build(p)
		now[p] = {"md5": d.md5_text(), "nodes": d.count("\n") + 1}
	if OS.get_environment("CALAMITY_R59_WRITE_BASE") == "1":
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


func test_hall_identical_with_every_r59_row_on() -> void:
	R54Scope.force = 4  # the Hall as the game builds it (a room under the test runner is not the current scene): the finale
	var off: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	var off2: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	assert_str(off2.md5_text()).override_failure_message("the Hall builds differently twice with the rows OFF").is_equal(off.md5_text())
	for id: StringName in R59_ROWS:
		F2Tunables.set_value(id, true)
	assert_bool(R59Scope.finale()).is_true()
	for acts: bool in [R59Scope.tutorial(), R59Scope.fades(), R59Scope.final_boss()]:
		assert_bool(acts).override_failure_message("an R59 scope acts in the finale with its row ON").is_false()
	var on: String = _hall_shape(await _build("res://rooms/finale/finale.tscn"))
	assert_int(on.count("\n")).is_equal(off.count("\n"))
	assert_str(on.md5_text()).override_failure_message("the Hall's tree changed with the R59 rows ON (no R59 row may act in the finale)").is_equal(off.md5_text())
	R54Scope.force = -1


## The Hall's tree without what moves on its own between two builds of the same scene (landing dust under Effects, the parallax bands'
## scroll positions): the nodes, their classes and resources, never their positions.
static func _hall_shape(d: String) -> String:
	var keep: PackedStringArray = []
	for ln: String in d.split("\n"):
		if ln.begins_with("Effects/"):
			continue
		var f: PackedStringArray = ln.split("|")
		if f.size() >= 4:
			keep.append("%s|%s|%s" % [f[0], f[1], f[3]])
	return "\n".join(keep)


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
		if d2 != d:  # name what moved (the first few lines that differ), so a red build says where
			var a: PackedStringArray = d.split("
")
			var b: PackedStringArray = d2.split("
")
			var shown: int = 0
			for i: int in mini(a.size(), b.size()):
				if a[i] != b[i] and shown < 6:
					print("r59_off_test: %s differs at line %d:
  1st %s
  2nd %s" % [p, i, a[i], b[i]])
					shown += 1
		assert_str(d2.md5_text()).override_failure_message("%s builds differently twice with the rows OFF" % p).is_equal(d.md5_text())
		now[p] = {"md5": d.md5_text(), "nodes": d.count("\n") + 1}
	if OS.get_environment("CALAMITY_R59_WRITE_BASE") == "1":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_STORY.get_base_dir()))
		var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(BASE_STORY), FileAccess.WRITE)
		f.store_string(JSON.stringify(now, " ", true) + "\n")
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
	Story.name_path = "user://tests/r59_off_story.cfg"
	Chain.chain_path = "user://tests/r59_off_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Story.scene_handler = func(_p: String) -> void: pass
	Chain.scene_handler = func(_p: String) -> void: pass
	Story.register_f2()
	R31Places.register_f2()
	R58Scope.register_f2(); R58Ridge.register_f2()
	R59Scope.register_f2()
	for id: StringName in R59_ROWS:
		F2Tunables.set_value(id, false)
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
	_clear_story_nodes()
	# Run 21 lesson 4: the town adds its light rig and its no-glow pass only when no "light_rig" / "post_grade" node is in the tree; in the gate an
	# earlier suite's leftover is one (found at step 0 of Run 56, after r52_w_warm_test .. r55_off_test): held out of the group here, put back after
	for g: StringName in [&"light_rig", &"post_grade"]:
		for n: Node in get_tree().get_nodes_in_group(g):
			print("r59_off_test: held a leftover out of group %s: %s" % [g, n.get_path()])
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


## The six rows exist after setup (Loadout registers them on every entry path), each at its DECIDED default (Run 59 flip: r59_talk_key and r59_fades ON,
## r59_tutorial, r59_title, r59_path ON, MIGRATIONS[22]; r59_final_boss OFF), on its tab.
const R59_DECIDED_ON: Array[StringName] = [&"r59_talk_key", &"r59_fades", &"r59_tutorial", &"r59_title", &"r59_path"]


func test_rows_registered_off_by_default() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()
	var tabs: Dictionary = {&"r59_tutorial": "WORLD", &"r59_fades": "FEEL", &"r59_talk_key": "STORY", &"r59_title": R59Scope.UI_TAB, &"r59_path": R59Scope.UI_TAB, &"r59_final_boss": Rimefang.TAB}
	assert_int(R59_ROWS.size()).is_equal(6)
	for id: StringName in R59_ROWS:
		assert_bool(F2Tunables.has(id)).override_failure_message("%s is not registered" % id).is_true()
		assert_bool(bool(F2Tunables.row(id).get("default", not _r59_decided(id)))).override_failure_message("%s is not at its decided default (%s)" % [id, _r59_decided(id)]).is_equal(_r59_decided(id))
		var on_tab: bool = false
		for r: Dictionary in F2Tunables.tabs.get(String(tabs[id]), []):
			on_tab = on_tab or r["id"] == id
		assert_bool(on_tab).override_failure_message("%s is not on tab %s" % [id, tabs[id]]).is_true()
	assert_bool(F2Tunables.R59_TALK_KEY_DEFAULT and F2Tunables.R59_FADES_DEFAULT and F2Tunables.R59_TUTORIAL_DEFAULT and F2Tunables.R59_TITLE_DEFAULT and F2Tunables.R59_PATH_DEFAULT).override_failure_message("the flipped rows are not ON by default").is_true()
	if F2Tunables.R59_FINAL_BOSS_DEFAULT:  # Run 60 flip proof: r59_final_boss may go ON at Run 60 (MIGRATIONS[23])
		assert_bool(F2Tunables.MIGRATIONS.get(23, {}).has(&"r59_final_boss")).override_failure_message("r59_final_boss ON by default but not in MIGRATIONS[23]").is_true()


## Each R59Scope function is false with every row OFF and follows its own row only (outside the finale: the Snow forced as the place).
func test_scope_follows_each_row_only() -> void:
	R55Scope.force = 1
	var fns: Array[Callable] = [R59Scope.tutorial, R59Scope.fades, R59Scope.talk_key, R59Scope.title, R59Scope.path, R59Scope.final_boss]
	for id: StringName in R59_ROWS:
		F2Tunables.set_value(id, false)
	for f: Callable in fns:
		assert_bool(bool(f.call())).override_failure_message("an R59 scope acts with every row OFF").is_false()
	for i: int in R59_ROWS.size():
		F2Tunables.set_value(R59_ROWS[i], true)
		for j: int in fns.size():
			assert_bool(bool(fns[j].call())).override_failure_message("%s ON: scope %d answers wrong" % [R59_ROWS[i], j]).is_equal(i == j)
		F2Tunables.set_value(R59_ROWS[i], false)
	R55Scope.force = -1


## Run 60 flip proof: R59_DECIDED_ON plus r59_final_boss when its const is ON (the lead may flip it at Run 60).
func _r59_decided(id: StringName) -> bool:
	return R59_DECIDED_ON.has(id) or (id == &"r59_final_boss" and F2Tunables.R59_FINAL_BOSS_DEFAULT)

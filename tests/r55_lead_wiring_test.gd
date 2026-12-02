extends GdUnitTestSuite
## Run 55 lead (step 0 item 7): the five R55 rows exist at their defaults and start with register_r48(); R55Scope keeps each row in its place
## (no R55 row acts in the finale; the BEGIN route = the showcase takes the sets and the clips only with R55 BEGIN PARTS, never a new enemy or
## world art); the room hook calls lane N's placements and lane D's world art only while their scope acts. LEARNED 4: a place per REAL scene path.

const ROWS: Array[StringName] = [&"r55_attack_sets", &"r55_enemy_anim", &"r55_new_enemies", &"r55_world_art", &"r55_begin"]
## [root script, scene, the place R55Scope must answer]: every path is a file that exists today (asserted).
const REAL_SCENES: Array[Array] = [
	["res://rooms/enemies/enemy_hall.gd", "res://rooms/enemies/enemy_hall.tscn", 0],  # the Enemy Hall: new types are shown here first
	["res://tools/r38/e_room.gd", "res://tools/r38/e_room.tscn", 0],  # the balance room's shell (the room it builds joins "snow_room" / "wasteland_room")
	["res://rooms/trials/trials.gd", "", 0],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/trail.tscn", 1],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/falls.tscn", 1],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/ridge.tscn", 1],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/mountain.tscn", 1],
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/join.tscn", 1],
	["res://rooms/snow/boss49/arena49.gd", "res://rooms/snow/boss49/arena49.tscn", 1],  # Rimefang's den is the Snow (Run 54 lane B)
	["res://rooms/snow/boss46/arena46.gd", "res://rooms/snow/boss46/arena46.tscn", 1],
	["res://game/world/wasteland/wasteland_room.gd", "res://rooms/wasteland/place44.tscn", 2],
	["res://game/world/wasteland/wasteland_room.gd", "res://rooms/wasteland/join_snow.tscn", 2],
	["res://game/world/wasteland/eye_arena.gd", "res://rooms/boss/wasteland_eye.tscn", 2],
	["res://rooms/forest/forest.gd", "res://rooms/forest/forest.tscn", 3],  # the showcase: frozen
	["res://rooms/forest/forest.gd", "res://rooms/forest/deep.tscn", 3],
	["res://rooms/boss/forest_boss.gd", "res://rooms/boss/forest_boss.tscn", 3],
	["res://rooms/story/home.gd", "res://rooms/story/home.tscn", 3],
	["res://rooms/story/awakening29.gd", "res://rooms/story/awakening29.tscn", 3],
	["res://rooms/finale/finale.gd", "res://rooms/finale/finale.tscn", 4],  # the finale: no R55 row
	["res://rooms/finale/opening.gd", "res://rooms/finale/opening.tscn", 4],
	["res://rooms/boss/desire_arena.gd", "res://rooms/boss/desire_arena.tscn", 4],
]


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r55()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R54Scope.force = -1
	R55Scope.force = -1
	R55Overlay.log.clear()


func after_test() -> void:
	R54Scope.force = -1
	R55Scope.force = -1
	R55Overlay.log.clear()
	F2Tunables.end_test()


func _any() -> bool:
	return R55Scope.attack_sets() or R55Scope.enemy_anim() or R55Scope.new_enemies() or R55Scope.world_art()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	var defaults: Dictionary = {&"r55_attack_sets": F2Tunables.R55_ATTACK_SETS_DEFAULT, &"r55_enemy_anim": F2Tunables.R55_ENEMY_ANIM_DEFAULT,
		&"r55_new_enemies": F2Tunables.R55_NEW_ENEMIES_DEFAULT, &"r55_world_art": F2Tunables.R55_WORLD_ART_DEFAULT, &"r55_begin": F2Tunables.R55_BEGIN_DEFAULT}
	for id: StringName in ROWS:
		assert_bool(F2Tunables.r55_row(id)).override_failure_message(String(id)).is_equal(bool(defaults[id]))
	assert_bool(F2Tunables.R55_WORLD_ART_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: painted scenery waits for GG's own word (CLAUDE.md, Run 14))
	assert_bool(F2Tunables.R55_BEGIN_DEFAULT).is_true()  # R58: ON by default since Run 58 (was: the showcase rule)


func test_every_row_off_means_nothing_acts_anywhere() -> void:
	for w: int in [0, 1, 2, 3, 4]:
		R55Scope.force = w
		assert_bool(_any()).override_failure_message("place %d" % w).is_false()


func test_the_finale_takes_no_r55_row() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	R55Scope.force = 4
	assert_bool(_any()).is_false()


func test_the_showcase_route_waits_for_begin_parts() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)
	F2Tunables.set_value(&"r55_begin", false)
	R55Scope.force = 3
	assert_bool(_any()).override_failure_message("the BEGIN route with R55 BEGIN PARTS off").is_false()
	F2Tunables.set_value(&"r55_begin", true)
	assert_bool(R55Scope.attack_sets() and R55Scope.enemy_anim()).is_true()
	assert_bool(R55Scope.new_enemies() or R55Scope.world_art()).override_failure_message("a new enemy or world art on the showcase route").is_false()
	F2Tunables.set_value(&"r55_begin", false)
	for w: int in [0, 1, 2]:  # off the BEGIN route the rows act without R55 BEGIN PARTS
		R55Scope.force = w
		assert_bool(R55Scope.attack_sets() and R55Scope.enemy_anim() and R55Scope.new_enemies()).override_failure_message("place %d" % w).is_true()
		assert_bool(R55Scope.world_art()).override_failure_message("world art, place %d" % w).is_equal(w != 0)


func test_each_row_alone() -> void:
	R55Scope.force = 1
	for id: StringName in ROWS:
		for other: StringName in ROWS:
			F2Tunables.set_value(other, other == id)
		assert_bool(R55Scope.attack_sets()).override_failure_message("sets with only %s" % id).is_equal(id == &"r55_attack_sets")
		assert_bool(R55Scope.enemy_anim()).override_failure_message("anim with only %s" % id).is_equal(id == &"r55_enemy_anim")
		assert_bool(R55Scope.new_enemies()).override_failure_message("new enemies with only %s" % id).is_equal(id == &"r55_new_enemies")
		assert_bool(R55Scope.world_art()).override_failure_message("world art with only %s" % id).is_equal(id == &"r55_world_art")


func test_scope_reads_the_tree() -> void:
	# Run 21 lesson 4: a test that reads a whole-tree group clears it first (an earlier suite in the same process, e.g. an OFF proof, can leave
	# a "snow_room" member behind: seen 00:05 on main, red only after r5x_off_test in one process) and restores it after
	var parked: Array[Array] = []
	for g: StringName in [&"snow_room", &"wasteland_room"]:
		for m: Node in get_tree().get_nodes_in_group(g):
			m.remove_from_group(g)
			parked.append([m, g])
	var scene_keep: Node = get_tree().current_scene
	get_tree().current_scene = null
	_scope_reads_the_tree()
	get_tree().current_scene = scene_keep
	for pair: Array in parked:
		if is_instance_valid(pair[0]):
			(pair[0] as Node).add_to_group(pair[1] as StringName)


func _scope_reads_the_tree() -> void:
	assert_int(R55Scope.where()).is_equal(0)
	var n: Node2D = Node2D.new()
	n.add_to_group(&"snow_room")
	get_tree().root.add_child(n)
	assert_int(R55Scope.where()).is_equal(1)
	n.remove_from_group(&"snow_room")
	n.add_to_group(&"wasteland_room")
	assert_int(R55Scope.where()).is_equal(2)
	n.free()
	assert_int(R55Scope.where()).is_equal(0)
	R54Scope.force = 3  # one map of the game: a test that forces Run 54's scope moves Run 55's too
	assert_int(R55Scope.where()).is_equal(3)


func test_a_place_per_real_scene_path() -> void:
	for row: Array in REAL_SCENES:
		var sp: String = String(row[0])
		var scene: String = String(row[1])
		assert_bool(FileAccess.file_exists(sp)).override_failure_message("no such script: %s" % sp).is_true()
		if scene != "":
			assert_bool(FileAccess.file_exists(scene)).override_failure_message("no such scene: %s" % scene).is_true()
			assert_str(FileAccess.get_file_as_string(scene)).override_failure_message("%s does not carry %s" % [scene, sp]).contains(sp)
		assert_int(R54Scope.place_of(sp, scene)).override_failure_message("%s | %s" % [sp, scene]).is_equal(int(row[2]))


func test_room_hook_calls_each_lane_only_while_its_scope_acts() -> void:
	var room: Node2D = Node2D.new()
	R55Scope.force = 1
	R55Overlay.apply(room, "snow", "trail")
	assert_array(R55Overlay.log).is_empty()  # the rows OFF: nothing read, nothing called
	F2Tunables.set_value(&"r55_new_enemies", true)
	R55Overlay.apply(room, "snow", "trail")
	assert_array(R55Overlay.log).is_equal(["spawn:snow/trail"])
	F2Tunables.set_value(&"r55_world_art", true)
	R55Overlay.log.clear()
	R55Overlay.apply(room, "snow", "falls")
	assert_array(R55Overlay.log).is_equal(["spawn:snow/falls", "world:snow/falls"])
	R55Overlay.log.clear()
	for w: int in [3, 4]:  # the showcase route and the finale: never
		R55Scope.force = w
		R55Overlay.apply(room, "forest", "forest")
	assert_array(R55Overlay.log).is_empty()
	room.free()


func test_placements_come_from_the_path_a_test_points_at() -> void:
	var keep: String = R55Overlay.placements_path
	R55Overlay.placements_path = "user://tests/r55_lead_placements.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	var f: FileAccess = FileAccess.open(R55Overlay.placements_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"snow/trail": [{"kind": "x", "x": 10, "y": 20}]}))
	f.close()
	assert_int(R55Overlay.placements("snow", "trail").size()).is_equal(1)
	assert_array(R55Overlay.placements("snow", "falls")).is_empty()
	R55Overlay.placements_path = "user://tests/r55_lead_no_such_file.json"
	assert_array(R55Overlay.placements("snow", "trail")).is_empty()
	R55Overlay.placements_path = keep

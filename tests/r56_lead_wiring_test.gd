extends GdUnitTestSuite
## Run 56 lead (step 0 item 7): the six R56 rows exist at their defaults and start with register_r48(); R56Scope keeps each row in its place
## (no R56 row acts in the finale; the lesson format acts only in the starting tutorial's places; the ghost lives inside the lesson format);
## the place hooks call each lane only while its scope acts; the space twin is asked only then. A place per REAL scene path (Run 54 lesson 5).

const ROWS: Array[StringName] = [&"r56_tutorial", &"r56_ghost", &"r56_recap", &"r56_backgrounds", &"r56_anim", &"r56_assets"]
const PLACES: Array[String] = ["", "home", "town", "training", "evening", "card", "road", "awakening", "forest", "deep"]
## [root script, scene, the place R55Scope must answer, the first-minutes place R56Scope must answer]: every path exists today (asserted).
const REAL_SCENES: Array[Array] = [
	["res://rooms/story/home28.gd", "res://rooms/story/home28.tscn", 3, "home"],
	["res://rooms/story/town.gd", "res://rooms/story/town.tscn", 3, "town"],
	["res://rooms/story/training.gd", "res://rooms/story/training.tscn", 3, "training"],
	["res://rooms/story/evening.gd", "res://rooms/story/evening.tscn", 3, "evening"],
	["res://rooms/story/card.gd", "res://rooms/story/card.tscn", 3, "card"],
	["res://rooms/story/road.gd", "res://rooms/story/road.tscn", 3, "road"],
	["res://rooms/story/awakening.gd", "res://rooms/story/awakening.tscn", 3, "awakening"],
	["res://rooms/story/awakening29.gd", "res://rooms/story/awakening29.tscn", 3, "awakening"],
	["res://rooms/forest/forest.gd", "res://rooms/forest/forest.tscn", 3, "forest"],
	["res://rooms/forest/forest.gd", "res://rooms/forest/deep.tscn", 3, "deep"],
	["res://rooms/story/home.gd", "res://rooms/story/home.tscn", 3, ""],  # Run 27's home (R28 ROUTE OFF): not the tutorial's
	["res://rooms/boss/forest_boss.gd", "res://rooms/boss/forest_boss.tscn", 3, ""],  # the Sapheart: frozen
	["res://game/world/snow/snow_room.gd", "res://rooms/snow/trail.tscn", 1, ""],
	["res://game/world/wasteland/wasteland_room.gd", "res://rooms/wasteland/place44.tscn", 2, ""],
	["res://rooms/enemies/enemy_hall.gd", "res://rooms/enemies/enemy_hall.tscn", 0, ""],
	["res://rooms/finale/finale.gd", "res://rooms/finale/finale.tscn", 4, ""],  # the finale: no R56 row
	["res://rooms/boss/desire_arena.gd", "res://rooms/boss/desire_arena.tscn", 4, ""],
]

var _twins_keep: Dictionary = {}


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r56()
	for id: StringName in ROWS:
		F2Tunables.set_value(id, false)
	R54Scope.force = -1
	R55Scope.force = -1
	R56Scope.force_place = "-"
	R56Places.log.clear()
	_twins_keep = R56Places.twins.duplicate()


func after_test() -> void:
	R54Scope.force = -1
	R55Scope.force = -1
	R56Scope.force_place = "-"
	R56Places.log.clear()
	R56Places.twins = _twins_keep
	F2Tunables.end_test()


func _all_on() -> void:
	for id: StringName in ROWS:
		F2Tunables.set_value(id, true)


func _any() -> bool:
	return R56Scope.tutorial() or R56Scope.ghost() or R56Scope.recap() or R56Scope.backgrounds() or R56Scope.anim() or R56Scope.assets()


func test_rows_registered_at_their_defaults() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r48()
	var defaults: Dictionary = {&"r56_tutorial": F2Tunables.R56_TUTORIAL_DEFAULT, &"r56_ghost": F2Tunables.R56_GHOST_DEFAULT,
		&"r56_recap": F2Tunables.R56_RECAP_DEFAULT, &"r56_backgrounds": F2Tunables.R56_BACKGROUNDS_DEFAULT,
		&"r56_anim": F2Tunables.R56_ANIM_DEFAULT, &"r56_assets": F2Tunables.R56_ASSETS_DEFAULT}
	for id: StringName in ROWS:
		var shown: bool = id != &"r56_ghost" and id != &"r56_recap"  # the two unbuilt rows are not in F2 (their ids stay, false)
		assert_bool(F2Tunables.has(id)).override_failure_message("%s: registered by register_r48()?" % id).is_equal(shown)
		assert_bool(F2Tunables.r56_row(id)).override_failure_message(String(id)).is_equal(bool(defaults[id]))


func test_every_row_off_means_nothing_acts_anywhere() -> void:
	for w: int in [0, 1, 2, 3, 4]:
		for p: String in PLACES:
			R55Scope.force = w
			R56Scope.force_place = p
			assert_bool(_any()).override_failure_message("place %d / '%s'" % [w, p]).is_false()


func test_the_finale_takes_no_r56_row() -> void:
	_all_on()
	R55Scope.force = 4
	for p: String in PLACES:
		R56Scope.force_place = p
		assert_bool(_any()).override_failure_message("the finale / '%s'" % p).is_false()


func test_the_lesson_format_acts_only_in_the_tutorial_places() -> void:
	_all_on()
	R55Scope.force = 3
	for p: String in PLACES:
		R56Scope.force_place = p
		var first10: bool = ["home", "town", "training", "forest"].has(p)
		assert_bool(R56Scope.tutorial()).override_failure_message("tutorial in '%s'" % p).is_equal(first10)
		assert_bool(R56Scope.ghost()).override_failure_message("ghost in '%s'" % p).is_equal(first10)
		assert_bool(R56Scope.recap() and R56Scope.backgrounds() and R56Scope.anim() and R56Scope.assets()).override_failure_message("the other rows in '%s'" % p).is_true()
	for w: int in [0, 1, 2]:  # off the BEGIN route: never the lesson format or the recap, whatever a stale place says
		R55Scope.force = w
		R56Scope.force_place = "training"
		assert_bool(R56Scope.tutorial() or R56Scope.ghost() or R56Scope.recap()).override_failure_message("place %d" % w).is_false()
		assert_bool(R56Scope.backgrounds() and R56Scope.anim() and R56Scope.assets()).override_failure_message("place %d" % w).is_true()


func test_the_ghost_lives_inside_the_lesson_format() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "training"
	F2Tunables.set_value(&"r56_ghost", true)
	assert_bool(R56Scope.ghost()).override_failure_message("the ghost with R56 TUTORIAL off").is_false()
	F2Tunables.set_value(&"r56_tutorial", true)
	assert_bool(R56Scope.ghost()).is_true()


func test_each_row_alone() -> void:
	R55Scope.force = 3
	R56Scope.force_place = "training"
	for id: StringName in ROWS:
		for other: StringName in ROWS:
			F2Tunables.set_value(other, other == id)
		assert_bool(R56Scope.tutorial()).override_failure_message("tutorial with only %s" % id).is_equal(id == &"r56_tutorial")
		assert_bool(R56Scope.ghost()).override_failure_message("ghost with only %s" % id).is_false()
		assert_bool(R56Scope.recap()).override_failure_message("recap with only %s" % id).is_equal(id == &"r56_recap")
		assert_bool(R56Scope.backgrounds()).override_failure_message("backgrounds with only %s" % id).is_equal(id == &"r56_backgrounds")
		assert_bool(R56Scope.anim()).override_failure_message("anim with only %s" % id).is_equal(id == &"r56_anim")
		assert_bool(R56Scope.assets()).override_failure_message("assets with only %s" % id).is_equal(id == &"r56_assets")


func test_a_place_per_real_scene_path() -> void:
	for row: Array in REAL_SCENES:
		var sp: String = String(row[0])
		var scene: String = String(row[1])
		assert_bool(FileAccess.file_exists(sp)).override_failure_message("no such script: %s" % sp).is_true()
		assert_bool(FileAccess.file_exists(scene)).override_failure_message("no such scene: %s" % scene).is_true()
		assert_str(FileAccess.get_file_as_string(scene)).override_failure_message("%s does not carry %s" % [scene, sp]).contains(sp)
		assert_int(R54Scope.place_of(sp, scene)).override_failure_message("where: %s | %s" % [sp, scene]).is_equal(int(row[2]))
		assert_str(R56Scope.place_of(sp, scene)).override_failure_message("place: %s | %s" % [sp, scene]).is_equal(String(row[3]))


func test_place_reads_the_tree_and_a_test_can_force_it() -> void:
	var scene_keep: Node = get_tree().current_scene
	get_tree().current_scene = null
	assert_str(R56Scope.place()).is_equal("")
	get_tree().current_scene = scene_keep
	R56Scope.force_place = "home"
	assert_str(R56Scope.place()).is_equal("home")
	R56Scope.force_place = ""
	assert_str(R56Scope.place()).is_equal("")


func test_the_place_hook_calls_each_lane_only_while_its_scope_acts() -> void:
	var room: Node2D = Node2D.new()
	R55Scope.force = 3
	R56Scope.force_place = "training"
	R56Places.apply(room, "training")
	R56Places.apply_forest(room)
	R56Places.apply_room(room, "forest", "forest")
	assert_array(R56Places.log).is_empty()  # the rows OFF: nothing read, nothing called
	F2Tunables.set_value(&"r56_backgrounds", true)
	R56Places.apply(room, "training")
	assert_array(R56Places.log).is_equal(["bands:training"])
	_all_on()
	R56Places.log.clear()
	R56Places.apply(room, "training")
	assert_array(R56Places.log).is_equal(["bands:training", "lessons:training", "anim:training"])
	R56Places.log.clear()
	R56Scope.force_place = "forest"
	R56Places.apply_forest(room)
	assert_array(R56Places.log).is_equal(["bands:forest", "lessons:forest", "anim:forest"])
	R56Places.log.clear()
	R56Scope.force_place = "road"  # a story scene outside the lessons: bands and motion, never the lesson format
	R56Places.apply(room, "road")
	assert_array(R56Places.log).is_equal(["bands:road", "anim:road"])
	R56Places.log.clear()
	R56Places.apply_room(room, "snow", "trail")
	R56Places.apply_room(room, "sapheart", "arena")  # the forest boss's arena: frozen
	assert_array(R56Places.log).is_equal(["polish:snow/trail"])
	R56Places.log.clear()
	R55Scope.force = 4  # the finale: never
	R56Places.apply(room, "training")
	R56Places.apply_forest(room)
	R56Places.apply_room(room, "snow", "trail")
	assert_array(R56Places.log).is_empty()
	room.free()


func test_the_mill_yard_is_one_place_under_the_tutorial_row() -> void:
	var room: Node2D = Node2D.new()
	R55Scope.force = 3
	R56Scope.force_place = "training"
	F2Tunables.set_value(&"r56_tutorial", true)  # ONLY the tutorial row: the yard's bands and pieces still come with it
	assert_bool(R56Scope.millyard()).is_true()
	R56Places.apply(room, "training")
	assert_array(R56Places.log).is_equal(["bands:training", "lessons:training", "anim:training"])
	R56Places.log.clear()
	R56Scope.force_place = "home"  # every other place keeps one row per lane
	assert_bool(R56Scope.millyard()).is_false()
	R56Places.apply(room, "home")
	assert_array(R56Places.log).is_equal(["lessons:home"])
	R56Places.log.clear()
	F2Tunables.set_value(&"r56_tutorial", false)  # the old yard (row OFF) takes a lane's row as before, and no Mill Yard
	F2Tunables.set_value(&"r56_backgrounds", true)
	R56Scope.force_place = "training"
	assert_bool(R56Scope.millyard()).is_false()
	R56Places.apply(room, "training")
	assert_array(R56Places.log).is_equal(["bands:training"])
	room.free()


func test_the_space_twin_is_asked_only_while_the_lesson_format_acts() -> void:
	R56Places.twins = {"training": "town"}  # a scene that exists today stands in for lane T's training56
	R55Scope.force = 3
	R56Scope.force_place = "training"
	assert_str(R56Places.twin("training", "training31")).override_failure_message("the row OFF").is_equal("training31")
	assert_str(R31Places.space_id("training")).override_failure_message("R31Places with the row OFF").is_equal("training31")
	F2Tunables.set_value(&"r56_tutorial", true)
	assert_str(R56Places.twin("training", "training31")).is_equal("town")
	assert_str(R31Places.space_id("training")).override_failure_message("R31Places asks the twin").is_equal("town")
	assert_str(R56Places.twin("home28", "home31")).override_failure_message("an id with no twin").is_equal("home31")
	R56Places.twins = {"training": "no_such_space_56"}
	assert_str(R56Places.twin("training", "training31")).override_failure_message("a twin whose scene is missing").is_equal("training31")
	R55Scope.force = 0  # off the BEGIN route: Run 31's twin
	R56Places.twins = {"training": "town"}
	assert_str(R56Places.twin("training", "training31")).is_equal("training31")

extends GdUnitTestSuite
## Run 52 W: the room rules the per-tick audit used that the float and pop-in suites do not cover (docs/goal52/ROOM_AUDIT.md "Checked, not faults"):
##   * a camera that does not snap when a room begins: the FIRST frame of every room on the BEGIN route is drawn from where the room starts, and the first ticks move it by no more than PixelCamera's own
##     caps (+ 6 px): Camera2D applies a moved position at its next physics tick, so a room's first rendered frame came from the scene's default (320, 180) (the Mountain starts 965 px from it);
##   * a streamed screen enters beyond the wake margin: AreaStream wants the screen under the camera and `ahead` on each side, so a chunk that follows a screen narrower than 384 px would
##     enter less than 64 px beyond the view's edge (RESEARCH.md s.3: wake 64-96 px past the edge): no Snow or Forest layout has one (the last screen of a room may be short: nothing follows it).

const ROOMS: Array[String] = ["res://rooms/forest/forest.tscn", "res://rooms/forest/deep.tscn", "res://rooms/forest/join_hall.tscn", "res://rooms/snow/trail.tscn",
	"res://rooms/snow/falls.tscn", "res://rooms/snow/ridge.tscn", "res://rooms/snow/mountain.tscn", "res://rooms/snow/join.tscn"]
const WAKE_MARGIN_PX: float = 64.0

var _room: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	F2Tunables.set_value(F2Tunables.R52_SNOW_ROOMS, true)  # the rule is for the shipped state (the rows ON); with them OFF the Forest and the Mountain draw one frame from the scene's default camera
	F2Tunables.set_value(F2Tunables.R52_FOREST_ROOMS, true)
	ForestRoom.register_f2()
	HeroHud.enabled = false
	GameState.reset()
	ForestRoute.scene_handler = func(_p: String) -> void: pass
	ForestRoom.data_override = {}
	ForestRoom.killed.clear()
	Kit.force_active = 1
	Kit.reset_story()
	SnowRoom.reset_for_test()
	F2Tunables.set_value(DeepForest.ROW, true)


func after_test() -> void:
	if _room != null and is_instance_valid(_room):
		_room.free()
	_room = null
	Kit.force_active = -1
	Kit.leave()
	ForestRoute.scene_handler = Callable()
	ForestRoom.data_override = {}
	SnowRoom.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _cam_of(room: Node) -> Camera2D:
	return room.get(&"cam") as Camera2D


func test_no_room_snaps_the_camera_in_its_first_ticks() -> void:
	var bad: Array[String] = []
	for path: String in ROOMS:
		_room = (load(path) as PackedScene).instantiate()
		add_child(_room)
		var cam: Camera2D = _cam_of(_room)
		var prev: Vector2 = cam.get_screen_center_position()
		for t: int in 8:
			await get_tree().physics_frame
			var p: Vector2 = cam.get_screen_center_position()
			if absf(p.x - prev.x) > 24.0 or absf(p.y - prev.y) > 18.0:
				bad.append("%s: tick %d moved the camera %s -> %s" % [path.get_file(), t, prev, p])
			prev = p
		_room.free()
		_room = null
	assert_array(bad).override_failure_message("\n".join(bad)).is_empty()


func _widths(chunks: Array) -> Array[float]:
	var out: Array[float] = []
	for c: Variant in chunks:
		out.append(float((c as Dictionary).get("x1", 0.0)) - float((c as Dictionary).get("x0", 0.0)))
	return out


func test_every_layout_streams_its_screens_in_beyond_the_wake_margin() -> void:
	var bad: Array[String] = []
	var dirs: Array[String] = ["res://data/snow/", "res://rooms/forest/"]
	var n: int = 0
	for dir: String in dirs:
		for f: String in DirAccess.get_files_at(dir):
			if not f.ends_with(".json"):
				continue
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + f))
			if not (v is Dictionary) or not (v as Dictionary).has("chunks"):
				continue
			var w: Array[float] = _widths((v as Dictionary)["chunks"] as Array)
			n += 1
			# chunk i (i >= 2) is asked for when the camera's centre reaches chunk i-1: it then lies width(i-1) - 320 px beyond the view's edge
			for i: int in range(2, w.size()):
				if w[i - 1] - 320.0 < WAKE_MARGIN_PX:
					bad.append("%s%s: chunk %d streams in %d px beyond the edge (the screen before it is %d px wide)" % [dir, f, i, roundi(w[i - 1] - 320.0), roundi(w[i - 1])])
	assert_int(n).override_failure_message("no layout was read").is_greater(8)
	assert_array(bad).override_failure_message("\n".join(bad)).is_empty()


## Run 52 W (the lead 14:31, the sharded gate): no suite leaves an R52 row ON in the saved F2 file. A test sets a row with persist OFF (clear_for_test) and ends with end_test();
## a row left `true` in user://f2_tunables.cfg would make every later process (a walk, a shard) run with it. Reads the file the way a launch would, whatever ran before this suite.
func test_no_r52_row_is_saved_on() -> void:
	if not FileAccess.file_exists(F2Tunables.SAVE_PATH):
		return
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load(F2Tunables.SAVE_PATH)).is_equal(OK)
	var bad: Array[String] = []
	for key: String in cf.get_section_keys("f2"):
		if key.begins_with("r52") and bool(cf.get_value("f2", key, false)) == true and cf.get_value("f2", key, false) is bool:
			var d: Variant = cf.get_value("f2_defaults", key, null)
			if d == null or not bool(d):
				bad.append(key)
	assert_array(bad).override_failure_message("saved ON in user://f2_tunables.cfg (a suite or tool leaked it): %s" % ", ".join(bad)).is_empty()

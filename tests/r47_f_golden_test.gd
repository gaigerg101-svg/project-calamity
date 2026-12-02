extends GdUnitTestSuite
## Run 47 lane F: THE GOLDEN. With every F2 DESIRE > R47 FLUID row OFF, a seeded fight draws Run 37's Desire exactly: the drawing on screen and Desire's rounded
## position, every tick, for the Hall (checkpoint 1), the Cloister (2) and the Fall (3). The fixtures (tests/fixtures/r47f/golden_<n>.json) were recorded with
## desire_visual.gd as it was BEFORE the Run 47 loader (git 91258f592); the hero stands still and cannot be hurt, so the brain's own RNG (seed 23) is the only dice.
## A tick where the air-only / form-lock swap fired is -1 (those read the absolute physics frame, which depends on the test order).
## Missing fixture: the test fails and writes what it saw to user://tests/r47_golden_<n>.json; copy it to the fixtures only from a build you trust.

const ROOM: String = "res://rooms/finale/finale.tscn"
const FIX: String = "res://tests/fixtures/r47f/golden_%d.json"
const TICKS: int = 900
static var out_path: String = "user://tests/r47_golden_%d.json"  ## where the observed run is written (never the real save folder: user:// is the slot's)

var _room: FinaleRoom
var _dir0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	_dir0 = DesireVisual.r47_dir
	DesireVisual.reset_assets()
	DesireVisual.register_f2()
	for r: StringName in [&"r47f_fluid_hall", &"r47f_fluid_cloister", &"r47f_fluid_fall"]:
		F2Tunables.set_value(r, false)  # the golden pins Run 37: the Hall row is ON by default since the lead's look (Run 47), so it is set OFF here, after the rows exist
	DirAccess.make_dir_recursive_absolute("user://tests")


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	DesireVisual.r47_dir = _dir0
	DesireVisual.reset_assets()
	F2Tunables.end_test()


func _record(cp: int) -> Dictionary:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	var d: DesireFinale = _room.desire
	var di: Array = []
	var xs: Array = []
	var ys: Array = []
	var last_sw: int = 0
	for t: int in TICKS:
		await get_tree().physics_frame
		var sw: int = d.visual.air_swaps + d.visual.lock_swaps
		di.append(-1 if sw != last_sw else d.visual.drawing)
		last_sw = sw
		xs.append(roundi(d.global_position.x))
		ys.append(roundi(d.global_position.y))
	var rec: Dictionary = {"cp": cp, "ticks": TICKS, "i": di, "x": xs, "y": ys}
	var f: FileAccess = FileAccess.open(out_path % cp, FileAccess.WRITE)
	f.store_string(JSON.stringify(rec))
	f.close()
	return rec


func _compare(cp: int) -> void:
	if OS.get_environment("CALAMITY_FIXED_FPS") != "1":
		return  # tweens and timers read the idle delta: without --fixed-fps 60 two runs of the same code differ. tools/r47f/run_suite.py (and lane_check_r47) run it so
		# and set CALAMITY_FIXED_FPS=1; the sharded gate does not, so there it pins nothing and says so below
	var rec: Dictionary = await _record(cp)
	var path: String = FIX % cp
	assert_bool(FileAccess.file_exists(path)).override_failure_message("fixture %s missing (observed run written to %s)" % [path, out_path % cp]).is_true()
	if not FileAccess.file_exists(path):
		return
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	for k: String in ["i", "x", "y"]:
		var a: Array = rec[k] as Array
		var b: Array = want[k] as Array
		assert_int(a.size()).is_equal(b.size())
		var bad: int = -1
		for t: int in mini(a.size(), b.size()):
			if int(a[t]) != int(b[t]):
				bad = t
				break
		assert_int(bad).override_failure_message("checkpoint %d: %s differs from Run 37 at tick %d (now %s, was %s)" % [cp, k, bad, str(a[maxi(bad, 0)]), str(b[maxi(bad, 0)])]).is_equal(-1)


func test_hall_is_run_37_exactly_with_the_rows_off() -> void:
	await _compare(1)


func test_cloister_is_run_37_exactly_with_the_rows_off() -> void:
	await _compare(2)


func test_fall_is_run_37_exactly_with_the_rows_off() -> void:
	await _compare(3)

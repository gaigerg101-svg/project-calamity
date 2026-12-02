extends GdUnitTestSuite
## Run 48 lane A: THE RUN 47 ON FIXTURES (REDTEAM 6). Nothing pinned "R48 OFF = Run 47": the Run 47 golden (r47_f_golden_test) sets the R47
## rows OFF and compares to Run 37. This suite sets every R48 row OFF (r48_lying_breath, r48_settle, r48_flinch) and leaves the R47 rows at their
## defaults (ON = Run 47 as shipped), then compares, tick by tick, to fixtures recorded at v3-r47-final (tests/fixtures/r48a/*.json):
##   * the ending: the drawing index `d_i` (and the shot) every tick from the first frame through the spare and the kill to the card;
##   * the Cloister's camera: its rounded position and offset every tick over a scripted 60 s run (the hero walks, stops, turns and jumps);
##   * the Hall: Desire's drawing by frame name (-1 on an air / form-lock swap tick, as the R47 golden) and its body sprite's drawn pixel position every tick of a
##     seeded fight in which a light (5) or heavy (8) hit-stop lands on it every 70 ticks (what the flinch row reacts to).
## The hero cannot be hurt; the brain's own seeded RNG is the only dice. Under --fixed-fps 60 only (CALAMITY_FIXED_FPS=1: tools/r47f/run_suite.py
## and the lane check set it; the sharded gate does not, so there it pins nothing).
## Missing fixture: the test fails and writes what it saw to user://tests/r48a_<name>.json; copy it into the fixtures only from v3-r47-final code.
## Expected changes that are FIXES, not rows (re-record after their merge, say so in the head): lane M's recover re-time (the Cloister's camera
## follows a Desire that moves the same, so it should hold; re-checked after M), lane A's Hall jump fixes (the Hall's drawings).
## RE-RECORDED: hall_drawings.json after A's Hall jump staging (item 3; 44 ticks differ, all inside the staged segments, positions identical);
## Run 47's own record stays beside it as hall_drawings_r47.json. The Cloister camera held through M's re-time (no re-record).

const ROOM: String = "res://rooms/finale/finale.tscn"
const FIX: String = "res://tests/fixtures/r48a/%s.json"
const R48_ROWS: Array[StringName] = [&"r48_lying_breath", &"r48_settle", &"r48_flinch"]
const HALL_TICKS: int = 1200
const CLOISTER_TICKS: int = 3600
const END_MAX: int = 4200
const MOVES: Array[StringName] = [&"move_left", &"move_right", &"jump", &"attack_a", &"grapple"]
static var out_path: String = "user://tests/r48a_%s.json"  ## where the observed run is written (the slot's user://, never GG's folder)

var _room: FinaleRoom
var _dir0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	CinemaShot.seen.clear()
	EndingShot.auto_choice = &""
	Projectile.clear_pool()
	_dir0 = DesireVisual.r47_dir
	DesireVisual.reset_assets()
	DesireVisual.register_f2()
	for r: StringName in R48_ROWS:
		F2Tunables.set_value(r, false)  # OFF before any row registers: F2Tunables._add keeps a value already set
	DirAccess.make_dir_recursive_absolute("user://tests")


func after_test() -> void:
	for a: StringName in MOVES:
		Input.action_release(a)
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	EndingShot.auto_choice = &""
	CinemaShot.seen.clear()
	HeroHud.enabled = true
	GameState.reset()
	DesireVisual.r47_dir = _dir0
	DesireVisual.reset_assets()
	F2Tunables.end_test()


static func fixed() -> bool:
	return OS.get_environment("CALAMITY_FIXED_FPS") == "1"


func _save(name: String, rec: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(out_path % name, FileAccess.WRITE)
	f.store_string(JSON.stringify(rec))
	f.close()


func _room_at(cp: int) -> FinaleRoom:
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
	return _room


## The ending through `choice`: d_i and the shot every tick until it finishes (or END_MAX ticks).
func _record_ending(choice: StringName) -> Dictionary:
	EndingShot.auto_choice = choice
	var s: EndingShot = EndingShot.play(get_tree())
	var fin: Array[bool] = [false]
	s.finished.connect(func() -> void: fin[0] = true)
	var di: Array = []
	var sh: Array = []
	for n: int in END_MAX:
		await get_tree().physics_frame
		if fin[0] or not is_instance_valid(s):
			break
		di.append(s.d_i)
		sh.append(s.shot)
	if is_instance_valid(s) and not fin[0]:
		s.skip()
	return {"choice": String(choice), "ticks": di.size(), "d_i": di, "shot": sh}


## The scripted Cloister run: a 240-tick cycle (right 60, still 30, left 60, still 30, right 60 with a jump), a jump every cycle at 30 too.
static func script_input(t: int) -> Dictionary:
	var c: int = t % 240
	var right: bool = c < 60 or c >= 180
	var left: bool = c >= 90 and c < 150
	var jump: bool = (c >= 30 and c < 44) or (c >= 190 and c < 204)
	return {&"move_right": right, &"move_left": left, &"jump": jump}


func _record_cloister() -> Dictionary:
	_room_at(2)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var px: Array = []
	var py: Array = []
	var oy: Array = []
	for t: int in CLOISTER_TICKS:
		var want: Dictionary = script_input(t)
		for a: StringName in want:
			if bool(want[a]):
				Input.action_press(a)
			else:
				Input.action_release(a)
		await get_tree().physics_frame
		if cam == null or not is_instance_valid(cam):
			cam = get_viewport().get_camera_2d()
		px.append(roundi(cam.global_position.x) if cam != null else -99999)
		py.append(roundi(cam.global_position.y) if cam != null else -99999)
		oy.append(roundi(cam.offset.y) if cam != null else -99999)
	for a: StringName in MOVES:
		Input.action_release(a)
	return {"ticks": CLOISTER_TICKS, "x": px, "y": py, "oy": oy}


func _record_hall() -> Dictionary:
	_room_at(1)
	var d: DesireFinale = _room.desire
	var di: Array = []
	var dn: Array = []
	var bx: Array = []
	var by: Array = []
	var last_sw: int = 0
	for t: int in HALL_TICKS:
		if t > 0 and t % 70 == 0:
			d.add_hitstop(5 if (t / 70) % 2 == 1 else 8)  # a landed light / heavy hit's freeze (combat/crunch.gd: 5 / 8)
		await get_tree().physics_frame
		var sw: int = d.visual.air_swaps + d.visual.lock_swaps
		di.append(-1 if sw != last_sw else d.visual.drawing)
		var names: Array = d.visual._im().get("frame_names", []) as Array
		dn.append("-1" if sw != last_sw else (String(names[d.visual.drawing]) if d.visual.drawing < names.size() else str(d.visual.drawing)))
		last_sw = sw
		var b: Sprite2D = d.visual.body
		bx.append(roundi(b.global_position.x + b.offset.x))
		by.append(roundi(b.global_position.y + b.offset.y))
	return {"ticks": HALL_TICKS, "i": di, "n": dn, "bx": bx, "by": by}


func _compare(name: String, rec: Dictionary, keys: Array[String]) -> void:
	_save(name, rec)
	var path: String = FIX % name
	assert_bool(FileAccess.file_exists(path)).override_failure_message("fixture %s missing (observed run written to %s)" % [path, out_path % name]).is_true()
	if not FileAccess.file_exists(path):
		return
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	for k: String in keys:
		var a: Array = rec[k] as Array
		var b: Array = want[k] as Array
		assert_int(a.size()).override_failure_message("%s: %s has %d ticks, Run 47 had %d" % [name, k, a.size(), b.size()]).is_equal(b.size())
		var bad: int = -1
		for t: int in mini(a.size(), b.size()):
			if str(a[t]) != str(b[t]) if (a[t] is String or b[t] is String) else int(a[t]) != int(b[t]):
				bad = t
				break
		assert_int(bad).override_failure_message("%s: %s differs from Run 47 at tick %d (now %s, was %s)" % [name, k, bad, str(a[maxi(bad, 0)]), str(b[maxi(bad, 0)])]).is_equal(-1)


func test_the_kill_ending_lies_as_run_47_with_the_rows_off() -> void:
	if not fixed():
		return
	_compare("ending_killed", await _record_ending(&"killed"), ["d_i", "shot"])


func test_the_spare_ending_lies_as_run_47_with_the_rows_off() -> void:
	if not fixed():
		return
	_compare("ending_spared", await _record_ending(&"spared"), ["d_i", "shot"])


func test_the_cloister_camera_is_run_47_with_the_rows_off() -> void:
	if not fixed():
		return
	_compare("cloister_camera", await _record_cloister(), ["x", "y", "oy"])


func test_the_hall_draws_run_47_with_the_rows_off() -> void:
	if not fixed():
		return
	_compare("hall_drawings", await _record_hall(), ["n", "bx", "by"])  # by frame NAME: an extension index moves whenever a segment before it gains a drawing

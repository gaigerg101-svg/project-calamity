extends GdUnitTestSuite
## Run 51 lane R (agreed with Q, 03:58): a plea begun in the air (a hit at the plea's threshold mid-bound) is DRAWN falling with R51 TRANSITIONS ON:
## the hit tick shows the flight clip's landing reach where he was hit (it hangs through the hit-stop), the next R51_DROP_F ticks fall to his snapped
## feet, accelerating, and land on the flight's landing drawing; then plea_in from its drawing 0. OFF: Q's line (standing on the floor at once).

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.set_value(&"r49_den", true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	RimefangClips.clear_cache()
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	R51QFixes.clear_cache()
	_r61_pin_rows()  # Run 61 flip proof


func after_test() -> void:
	_r61_unpin_rows()  # Run 61 flip proof
	if boss != null and is_instance_valid(boss):
		boss.free()
	boss = null
	if arena != null and is_instance_valid(arena):
		arena.free()
	arena = null
	RimefangR46._den_active = false
	RimefangR46._r50_cached_key = -1
	RimefangR46.seen.clear()
	RimefangClips.clear_cache()
	R51QFixes.clear_cache()
	F2Tunables.end_test()


func _den() -> RimefangR46:
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	return boss


## Mid-air as the audit caught him (Q's helper): the middle of a bound 60 px over the floor; then the hit that leaves him at the plea's threshold.
func _in_the_air_at_the_plea(b: RimefangR46) -> void:
	b.settle_on(Vector2(700.0, FLOOR_Y))
	b._pos = Vector2(737.0, 900.0)  # (Q's 940 draws the bound's bottom only 18 px over the floor with R50 FRAMES: 40 px higher here)
	b.mv["lp_from"] = Vector2(1100.0, 956.0)
	b.mv["lp_t"] = 20
	b.draw_flight(Vector2(-1.0, 0.1), false)
	b._place()
	b.health.hp = int(Rimefang.data().get("plea_hp", 1))


func test_on_the_plea_in_the_air_falls_from_where_he_was_hit() -> void:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
	RimefangClips.clear_cache()
	var b: RimefangR46 = _den()
	_in_the_air_at_the_plea(b)
	var pre: float = R51QFixes.drawn_bottom(b.body)
	assert_float(pre).override_failure_message("the setup is in the air: %.0f" % pre).is_less(FLOOR_Y - 20.0)
	b._end_brain()
	b._begin_plea()
	assert_float(b._pos.y).is_equal(FLOOR_Y)
	var hit: float = R51QFixes.drawn_bottom(b.body)
	assert_float(absf(hit - pre)).override_failure_message("the hit tick hangs where he was hit: %.0f vs %.0f" % [hit, pre]).is_less_equal(3.0)
	var last: float = hit
	for t: int in R46Look.R51_DROP_F:
		b.state_f = t
		b._show("ending")
		b._place()
		var low: float = R51QFixes.drawn_bottom(b.body)
		assert_float(low).override_failure_message("tick %d: never back up (%.0f after %.0f)" % [t, low, last]).is_greater_equal(last - 1.0)
		last = low
	assert_float(last).override_failure_message("the drop lands on the floor: %.0f" % last).is_between(FLOOR_Y - 3.0, FLOOR_Y)
	b.state_f = R46Look.R51_DROP_F
	b._show("ending")
	assert_str(b._cur_clip).override_failure_message("then the plea's own clip from its drawing 0").is_equal("plea_in")


func test_off_is_qs_standing_at_once() -> void:
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, false)
	RimefangClips.clear_cache()
	var b: RimefangR46 = _den()
	_in_the_air_at_the_plea(b)
	b._end_brain()
	var low: float = R51QFixes.drawn_bottom(b.body)
	assert_float(low).is_between(FLOOR_Y - 2.0, FLOOR_Y)



class StubDen:
	extends Node2D
	signal collapsed(id: StringName)
	var cam: Camera2D = null

	func _ready() -> void:
		cam = Camera2D.new()
		cam.position = Vector2(640, 900)
		add_child(cam)

	func is_den() -> bool:
		return true

	func set_phase(_n: int) -> void:
		pass

	func collapse(_id: String) -> void:
		pass

	func segment_rect(_n: int) -> Rect2:
		return Rect2(0, 0, 1280, 1080)

	func boss_spawn(_n: int) -> Vector2:
		return Vector2(1100, 1000)

	func anchors_for_phase(_n: int) -> Array:
		return []

	func perches(_n: int) -> Array:
		return [{"pos": [336, 1000], "kind": "floor", "x0": 32, "x1": 1248}, {"pos": [32, 512], "kind": "wall_l", "y0": 24, "y1": 1000},
			{"pos": [1248, 512], "kind": "wall_r", "y0": 24, "y1": 1000}]


# Run 61 flip proof (the lead's helper, docs/goal61/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R61_PINNED: Array[StringName] = [&"r61_no_choice"]
var _r61_saved: Dictionary = {}


func _r61_pin_rows() -> void:
	for id: StringName in _R61_PINNED:
		if not _r61_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r61_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r61_unpin_rows() -> void:
	for id: StringName in _r61_saved:
		var v: Variant = _r61_saved[id]
		F2Tunables.set_value(id, v if v != null else _r61_default(id))
	_r61_saved.clear()


func _r61_default(id: StringName) -> bool:
	match id:
		&"r61_yard": return F2Tunables.R61_YARD_DEFAULT
		&"r61_menu": return F2Tunables.R61_MENU_DEFAULT
		&"r61_death": return F2Tunables.R61_DEATH_DEFAULT
		&"r61_feel": return F2Tunables.R61_FEEL_DEFAULT
		&"r61_no_choice": return F2Tunables.R61_NO_CHOICE_DEFAULT
		&"r61_route": return F2Tunables.R61_ROUTE_DEFAULT
		&"r61_snow": return F2Tunables.R61_SNOW_DEFAULT
		&"r61_sfx": return F2Tunables.R61_SFX_DEFAULT
		&"r61_songs": return F2Tunables.R61_SONGS_DEFAULT
	return false

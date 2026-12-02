extends GdUnitTestSuite
## Run 52 lane R (item 4, F2 SNOW BOSS > R52 RIMEFANG): the killing blow from the plea. Run 45's _begin_kill draws "the last roar" (its death strip's STANDING drawing 0) and the
## 18-tick freeze holds it, so he lay down, stood up in one tick and was put back down by x_plea_death after the freeze. With the row ON the freeze holds x_plea_death's first
## drawing (the jolt, still lying) and the death's clips follow from it; OFF it is Run 51's blow.

const FLOOR_Y: float = 1000.0
var boss: RimefangR46 = null
var arena: Node2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r49()
	F2Tunables.register_r50()
	F2Tunables.register_r51()
	F2Tunables.register_r52()
	F2Tunables.set_value(&"r49_den", true)
	F2Tunables.set_value(&"r49_rig_anim", true)
	F2Tunables.set_value(F2Tunables.R50_TELEGRAPHS, true)
	F2Tunables.set_value(F2Tunables.R50_FRAMES, true)
	F2Tunables.set_value(F2Tunables.R51_FIXES, true)
	F2Tunables.set_value(F2Tunables.R51_TRANSITIONS, true)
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


func _plea(on: bool) -> RimefangR46:
	F2Tunables.set_value(F2Tunables.R52_RIMEFANG, on)
	RimefangClips.clear_cache()
	arena = StubDen.new()
	add_child(arena)
	boss = RimefangR46.make_for(arena) as RimefangR46
	add_child(boss)
	boss.settle_on(Vector2(700.0, FLOOR_Y))
	boss.health.hp = int(Rimefang.data().get("plea_hp", 1))
	boss._end_brain()
	boss._begin_plea()
	for t: int in [0, 5, 70]:  # plea_in, then the lying idle
		boss.state_f = t
		boss._show("ending")
		boss._place()
	return boss


func _tex(b: RimefangR46) -> String:
	return b.body.texture.resource_path.get_file() if b.body.texture != null else ""


func test_on_the_blow_freeze_holds_the_lying_jolt() -> void:
	var b: RimefangR46 = _plea(true)
	assert_str(_tex(b)).is_equal("plea.png")
	b._begin_kill()
	assert_str(_tex(b)).override_failure_message("the blow's freeze must not draw Run 45's standing last roar").is_equal("x_plea_death.png")
	assert_float(b.body.region_rect.position.x).is_equal(0.0)  # drawing 0 of the bridge
	# the clips go on from it: the next kill ticks stay on the bridge's lying drawings, then the death's own
	for t: int in 18:
		b.state_f = t
		b._show("ending")
		assert_str(_tex(b)).is_equal("x_plea_death.png")


func test_off_is_run_51s_blow() -> void:
	var b: RimefangR46 = _plea(false)
	b._begin_kill()
	assert_str(_tex(b)).override_failure_message("OFF: Run 45's last roar (its death strip)").is_equal("death.png")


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

extends GdUnitTestSuite
## Run 36 lane B item 3: the Lantern Bloom (game/enemies/forest/lantern_bloom.gd), the new Forest / Deep enemy that asks SHOOT.
##   * its tell is >= 24 ticks (rule C6) and the recovery leaves a gap >= 30;
##   * the tell's spawn flash IS a WarnedShot waiting at the bulb for exactly the tell, with the impact point predicted near where he stood;
##   * F2 FX > R36 NEW ENEMIES OFF: it does not stand in the room.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/forest/lantern_bloom.tscn"

var _hero: Hero = null
var _b: LanternBloom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_b):
		_b.free()
	ForestHazards.clear(get_tree())
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_b = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(gap: float) -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_b = (load(SCENE) as PackedScene).instantiate() as LanternBloom
	_b.position = Vector2(gap, FLOOR_Y)
	_hero.get_parent().add_child(_b)
	await _wait(2)


func test_the_tell_and_the_gap_meet_the_numbers() -> void:
	var d: Dictionary = IchorEnemy.load_data(&"forest_lantern_bloom")
	var j: Dictionary = (d["attacks"] as Dictionary)["seed"] as Dictionary
	assert_int(int(j["tell_f"])).is_greater_equal(R35Combat.tell_min_ticks())
	assert_int(int(j["recover_f"])).is_greater_equal(int(R35Combat.num("gap_min_f", 30.0)))
	assert_int(int(d["hp"])).is_between(3, 8)
	assert_float(float(d["min_px"])).is_less(float(d["range_px"]))


func test_the_tell_is_a_warned_shot_that_shows_where_it_will_land() -> void:
	await _place(200.0)
	_hero.invulnerable = true
	var seen: WarnedShot = null
	for _i: int in 240:
		await get_tree().physics_frame
		for n: Node in get_tree().get_nodes_in_group(WarnedShot.GROUP):
			if n is WarnedShot:
				seen = n as WarnedShot
		if seen != null:
			break
	assert_object(seen).is_not_null()
	var tell: int = int(((IchorEnemy.load_data(&"forest_lantern_bloom")["attacks"] as Dictionary)["seed"] as Dictionary)["tell_f"])
	assert_int(seen.warn_f).override_failure_message("the flash must last the whole tell").is_equal(tell)
	assert_vector(seen.impact).is_not_equal(Vector2.ZERO)
	assert_float(absf(seen.impact.x - _hero.global_position.x)).override_failure_message("the glow lies %.0f px from where he stood" % absf(seen.impact.x - _hero.global_position.x)).is_less(40.0)
	var at: Vector2 = seen.global_position
	await _wait(tell - 4)
	assert_vector(seen.global_position).is_equal(at)  # it waits at the bulb for the tell


func test_off_row_it_is_not_in_the_room() -> void:
	LanternBloom.register_f2()
	F2Tunables.set_value(LanternBloom.ROW, false)
	await _place(200.0)
	await _wait(3)
	assert_bool(not is_instance_valid(_b) or _b.is_queued_for_deletion()).is_true()

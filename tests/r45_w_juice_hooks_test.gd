extends GdUnitTestSuite
## Run 45 W (GG 22 Nov: "more camera shakes"): JuiceHooks shakes the camera through Juice.shake(weight) when a HEAVY enemy dies (heavy 4 / 10), a MEDIUM one (light 2 / 6) and on a perfect parry (light);
## a light enemy and a clipped parry never; two hook shakes are at least GAP_F ticks apart; data/config.json r45w juice_hooks = false silences it. (The hooks install only in a window: the handlers are called here.)

var _got: Array[Vector2i] = []


class Fake extends Node2D:
	var weight: StringName = &"medium"


func _on_shake(px: int, f: int) -> void:
	_got.append(Vector2i(px, f))


func before_test() -> void:
	Juice.reset()
	JuiceHooks.last_f = -1000
	JuiceHooks.fired.clear()
	_got.clear()
	Events.camera_shake.connect(_on_shake)


func after_test() -> void:
	if Events.camera_shake.is_connected(_on_shake):
		Events.camera_shake.disconnect(_on_shake)
	Juice.reset()


func _die(weight: StringName) -> void:
	var e: Fake = Fake.new()
	e.weight = weight
	add_child(e)
	JuiceHooks._on_enemy_died(e, Vector2.ZERO, 0)
	e.free()


func test_a_a_heavy_death_shakes_heavy_a_medium_one_light_a_light_one_never() -> void:
	_die(&"heavy")
	assert_that(_got.back()).is_equal(Vector2i(4, 10))
	JuiceHooks.last_f = -1000
	_die(&"medium")
	assert_that(_got.back()).is_equal(Vector2i(2, 6))
	JuiceHooks.last_f = -1000
	var n: int = _got.size()
	_die(&"light")
	assert_int(_got.size()).override_failure_message("a light enemy must not shake").is_equal(n)


func test_b_two_hook_shakes_keep_the_gap() -> void:
	_die(&"heavy")
	_die(&"heavy")  # the same tick: the gap holds
	assert_int(_got.size()).is_equal(1)


func test_c_only_a_perfect_parry_shakes() -> void:
	JuiceHooks._on_parried(null, null, false)
	assert_int(_got.size()).is_equal(0)
	JuiceHooks._on_parried(null, null, true)
	assert_int(_got.size()).is_equal(1)
	assert_that(_got[0]).is_equal(Vector2i(2, 6))

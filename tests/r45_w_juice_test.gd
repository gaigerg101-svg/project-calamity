extends GdUnitTestSuite
## Run 45 W (the shared juice interface, docs/goal45/LANE_RULES.md "Juice"): Juice.shake(weight) sends the data's pixels / ticks to the camera (light 2 / 6, heavy 4 / 10, boss kill 6 / 20),
## the old Juice.shake(px, ticks, power, source) calls keep their power gate, and Juice.flash() is a short LIGHT (group light_sources, no drawing) that fades and frees itself.

var _got: Array[Vector2i] = []


func _on_shake(px: int, f: int) -> void:
	_got.append(Vector2i(px, f))


func before_test() -> void:
	Juice.reset()
	_got.clear()
	Events.camera_shake.connect(_on_shake)


func after_test() -> void:
	if Events.camera_shake.is_connected(_on_shake):
		Events.camera_shake.disconnect(_on_shake)
	for n: Node in get_tree().get_nodes_in_group(&"light_sources"):
		if n is JuiceFlash:
			n.free()  # a failed assert must not leave a flash for the next suite


func test_each_weight_sends_its_pixels_and_ticks() -> void:
	assert_bool(Juice.shake(&"light")).is_true()
	assert_bool(Juice.shake(&"heavy")).is_true()
	assert_bool(Juice.shake(&"boss_kill")).is_true()
	assert_int(_got.size()).is_equal(3)
	assert_that(_got[0]).is_equal(Vector2i(2, 6))
	assert_that(_got[1]).is_equal(Vector2i(4, 10))
	assert_that(_got[2]).is_equal(Vector2i(6, 20))


func test_a_name_that_is_not_a_weight_never_shakes() -> void:
	assert_bool(Juice.shake(&"gigantic")).is_false()
	assert_int(_got.size()).is_equal(0)


func test_the_old_int_call_keeps_its_power_gate() -> void:
	assert_bool(Juice.shake(3, 8, 0.2, &"r45w_a")).is_false()  # under BIG: a light move never shook
	assert_bool(Juice.shake(3, 8, 1.0, &"r45w_a")).is_true()
	assert_bool(Juice.shake(3, 8, 1.0, &"r45w_a")).is_false()  # the same source inside COOLDOWN_F
	assert_int(_got.size()).is_equal(1)


func test_flash_is_a_light_that_fades_and_frees_itself() -> void:
	var f: JuiceFlash = Juice.flash(Vector2(40.0, 60.0), 64, 4)
	assert_object(f).is_not_null()
	assert_bool(f.is_in_group(&"light_sources")).is_true()
	assert_int(f.light_radius_px).is_equal(64)
	assert_float(f.light_energy).is_greater(1.0)
	assert_bool(f.has_method(&"_draw")).is_false()  # it draws nothing: light, never sprite alpha
	var e0: float = f.light_energy
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_instance_valid(f):
		assert_float(f.light_energy).is_less(e0)
	for i: int in 6:
		await get_tree().physics_frame
	assert_bool(is_instance_valid(f) and not f.is_queued_for_deletion()).is_false()

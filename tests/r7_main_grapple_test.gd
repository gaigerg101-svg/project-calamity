extends GdUnitTestSuite
## Run 07 main (GG, 9 Nov: "grapple needs to function and feel exactly like terraria grapple ... similar snappy feel but also let go and it
## maintains momentum"). F2 GRAPPLE > GRAPPLE STYLE = TERRARIA (default): the hook flies 14 px/tick up to 300 px, the pull is a constant
## 11 px/tick straight at the hook (no ramp, no ease), he hangs still at the hook (no swing), a jump mid-pull is a real jump that keeps the
## sideways speed, letting go keeps ALL the speed (no cap). Measured on the real hero with injected input, a wall face 120 px away.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CHEST_Y: float = FLOOR_Y - 30.0

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Input.action_release(&"grapple")
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left", &"move_up", &"move_down"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.end_test()


func _arena(wall_x: float = 120.0, high: float = 4.0) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_hero.grapple.aim_point = Vector2(wall_x + 40.0, CHEST_Y - high)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	MoveKit.box(_hero.get_parent(), Rect2(wall_x, 200, 60, 400))
	return _hero


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _throw_and_latch(max_ticks: int = 60) -> int:
	Input.action_press(&"grapple")
	await _wait(1)
	Input.action_release(&"grapple")
	for i: int in max_ticks:
		if _hero.grapple.latches > 0:
			return i + 1
		await _wait(1)
	return -1


func test_terraria_is_the_default_style() -> void:
	_arena()
	await _wait(2)
	assert_bool(Grapple.terraria()).is_true()
	assert_int(Grapple.preset()).is_equal(Grapple.PRESET_TERRARIA)
	assert_float(_hero.grapple.hook_speed()).is_equal(14.0)
	assert_float(_hero.grapple.range_px()).is_equal(300.0)
	assert_float(_hero.grapple.num(&"cap")).is_equal(0.0)
	# GG's saved GRAPPLE PRESET (BALANCED) does not hide it: only GRAPPLE STYLE = 1 brings the Run 06 presets back
	F2Tunables.set_value(&"grapple_preset", 1.0)
	assert_bool(Grapple.terraria()).is_true()
	F2Tunables.set_value(&"grapple_style", 1.0)
	assert_int(Grapple.preset()).is_equal(Grapple.PRESET_BALANCED)


func test_the_pull_is_a_constant_snappy_speed_and_he_hangs_still() -> void:
	_arena()
	await _wait(4)
	var latch_ticks: int = await _throw_and_latch()
	assert_int(latch_ticks).is_between(1, 12)
	var speeds: Array[float] = []
	var n: int = 0
	while _hero.grapple.phase == Grapple.PHASE_PULL and n < 120:
		await _wait(1)
		n += 1
		if _hero.grapple.phase == Grapple.PHASE_PULL:
			speeds.append(_hero.grapple.pull_speed_now)
	assert_str(String(_hero.grapple.phase)).is_equal("hold")
	assert_bool(_hero.grapple.swinging).is_false()
	assert_int(speeds.size()).is_greater(3)
	# every pull tick but the last (cut to land on the hold point) is the full 11 px/tick: no ramp up, no ease down
	for i: int in speeds.size() - 1:
		assert_float(speeds[i]).is_equal_approx(11.0, 0.01)
	var held: Vector2 = _hero.global_position
	await _wait(20)
	assert_vector(_hero.global_position).is_equal(held)


func test_letting_go_mid_pull_keeps_all_the_speed() -> void:
	# a block hanging up and to the right (no wall in the way after the release)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	MoveKit.box(_hero.get_parent(), Rect2(200, 230, 80, 30))
	_hero.grapple.aim_point = Vector2(240.0, 250.0)
	await _wait(4)
	await _throw_and_latch()
	await _wait(4)
	assert_str(String(_hero.grapple.phase)).is_equal("pull")
	var v_pull: Vector2 = _hero.velocity
	assert_float(v_pull.x).is_greater(300.0)
	Input.action_press(&"jump")
	await _wait(1)
	Input.action_release(&"jump")
	var rel: Dictionary = _hero.grapple.last_release
	assert_str(String(rel.get("how", ""))).is_equal("jump")
	assert_float(float(rel["vx"])).is_equal_approx(v_pull.x, 1.0)  # the sideways speed is all kept (no cap)
	assert_float(float(rel["vy"])).is_less_equal(-_hero.tuning.jump_speed + 0.01)  # and it is a real jump
	await _wait(8)
	assert_float(_hero.velocity.x).is_greater(v_pull.x - 1.0)  # still flying at the pull's sideways speed 8 ticks later


func test_a_miss_comes_back_after_300_px() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_hero.grapple.aim_point = Vector2(2000.0, CHEST_Y)
	await _wait(4)
	Input.action_press(&"grapple")
	await _wait(1)
	Input.action_release(&"grapple")
	var far: float = 0.0
	for i: int in 60:
		await _wait(1)
		far = maxf(far, _hero.grapple.hook_pos.distance_to(_hero.grapple.pull_point()))
	assert_int(_hero.grapple.latches).is_equal(0)
	assert_float(far).is_between(280.0, 316.0)


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	R63Scope.register_f2()  # K's finding: the rows exist first, or a later register sets the flipped default over the pin
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false

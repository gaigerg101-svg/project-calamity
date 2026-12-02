extends GdUnitTestSuite
## Run 06 lane B, B3 (footsteps first): the PixelLab body emits Events.hero_footstep on its run contact drawings and its landings; here the REAL hero (PixelLab
## body, real physics) runs, jumps and lands, and we read what the sound engine was asked to play (SoundCues.id_log).
##  - every footstep event reaches a foot_<surface> sound (stone by default; a floor with meta "surface" picks that set; a set with no stream falls back to stone)
##  - round robin: never the same file twice in a row; pitch within +/- 5 %
##  - one jump = one cloth_jump, one hard landing = one cloth_land (the body and the combat node both used to play them: doubled)

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _steps: int = 0


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	_steps = 0
	SoundCues.id_log.clear()


func after_test() -> void:
	for a: StringName in [&"jump", &"move_right", &"move_left"]:
		Input.action_release(a)
	if Events.hero_footstep.is_connected(_on_step):
		Events.hero_footstep.disconnect(_on_step)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _on_step(_pos: Vector2, _foot: int, _kind: StringName) -> void:
	_steps += 1


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_body() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	Events.hero_footstep.connect(_on_step)


func _ids(prefix: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in SoundCues.id_log:
		if String(e["id"]).begins_with(prefix):
			out.append(e)
	return out


func test_a_running_hero_makes_footsteps_by_round_robin_with_small_pitch_changes() -> void:
	_new_body()
	await _wait(20)  # settle on the floor
	SoundCues.id_log.clear()
	_steps = 0
	Input.action_press(&"move_right")
	await _wait(150)
	Input.action_release(&"move_right")
	var feet: Array[Dictionary] = _ids("foot_")
	assert_int(_steps).override_failure_message("the body emitted no footstep events while running").is_greater(5)
	assert_int(feet.size()).override_failure_message("footsteps played %d, body events %d" % [feet.size(), _steps]).is_greater(5)
	# the 5-tick throttle drops only a near-duplicate: at least 60% of the events are heard
	assert_float(float(feet.size()) / float(_steps)).is_greater(0.6)
	var last: String = ""
	for e: Dictionary in feet:
		assert_str(String(e["id"])).is_equal("foot_stone")
		var files: Array = e["files"]
		assert_int(files.size()).is_equal(1)
		assert_str(String(files[0])).override_failure_message("the same footstep file twice in a row").is_not_equal(last)
		last = String(files[0])
		for p: float in (e["pitches"] as Array):
			assert_float(p).is_between(0.95, 1.05)
	# no cloth rustle while only running
	assert_int(_ids("cloth_").size()).is_equal(0)


func test_one_jump_is_one_cloth_jump_and_one_hard_landing_is_one_cloth_land_and_a_land_step() -> void:
	_new_body()
	await _wait(20)
	SoundCues.id_log.clear()
	Input.action_press(&"jump")
	await _wait(4)
	Input.action_release(&"jump")
	await _wait(120)  # up, down, land
	var jumps: Array[Dictionary] = _ids("cloth_jump")
	var lands: Array[Dictionary] = _ids("cloth_land")
	assert_int(jumps.size()).override_failure_message("cloth_jump played %d times for one jump" % jumps.size()).is_equal(1)
	assert_int(lands.size()).override_failure_message("cloth_land played %d times for one landing" % lands.size()).is_equal(1)
	assert_bool((jumps[0]["files"] as Array).size() == 1 and String((jumps[0]["files"] as Array)[0]).begins_with("fx_cloth_jump")).is_true()
	assert_bool((lands[0]["files"] as Array).size() == 1 and String((lands[0]["files"] as Array)[0]).begins_with("fx_cloth_land")).is_true()
	assert_int(_ids("foot_").size()).override_failure_message("a landing makes one boot sound").is_equal(1)


func test_the_floor_surface_picks_the_foot_set_and_a_set_with_no_stream_falls_back_to_stone() -> void:
	_new_body()
	await _wait(20)
	# the floor box of the arena is the only body below him: give it a surface
	var floor_body: StaticBody2D = null
	for c: Node in _hero.get_parent().get_children():
		if c is StaticBody2D:
			floor_body = c as StaticBody2D
			break
	assert_object(floor_body).is_not_null()
	floor_body.set_meta(&"surface", "wood")
	SoundCues.id_log.clear()
	Events.hero_footstep.emit(_hero.global_position, 0, &"run")
	var feet: Array[Dictionary] = _ids("foot_")
	assert_int(feet.size()).is_equal(1)
	# wood has no stream yet: the call is still logged as wood's wish but a stone file is played (never silence)
	assert_bool((feet[0]["files"] as Array).size() == 1 and String((feet[0]["files"] as Array)[0]).begins_with("fx_foot_stone")).override_failure_message("wood fell back to: %s" % str(feet[0])).is_true()

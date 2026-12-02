extends GdUnitTestSuite
## Run 13 lane B: the turnaround (GG: faster than a start, about 4 ticks) on real input, and the back-pedal's boots: the planted boot must travel FORWARD in the drawing (a run played forward while going backward is a moonwalk).

const CLIP_DIR: String = "res://data/anim/hero_pl/"
const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _spawn() -> void:
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")


## Ticks from the press of the other way until he is at full speed that way.
func _reversal_ticks() -> int:
	await _wait(10)
	Input.action_press(&"move_right")
	await _wait(40)
	assert_float(_hero.velocity.x).override_failure_message("not at full speed: %f" % _hero.velocity.x).is_equal_approx(_hero.run_speed(), 0.5)
	var full: float = _hero.run_speed()
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	var n: int = 0
	while n < 40 and _hero.velocity.x > -full + 0.5:
		await _wait(1)
		n += 1
	Input.action_release(&"move_left")
	return n


func test_a_full_reversal_takes_about_4_ticks() -> void:
	_spawn()
	var n: int = await _reversal_ticks()
	print("R13B TURNAROUND: %d ticks" % n)
	assert_int(n).override_failure_message("full reversal took %d ticks" % n).is_between(3, 5)


func test_a_start_from_rest_stays_at_8_ticks_even_after_a_turn() -> void:
	_spawn()
	await _reversal_ticks()
	await _wait(30)  # let go: he stops, and the turn is over
	assert_float(absf(_hero.velocity.x)).is_less(1.0)
	Input.action_press(&"move_left")
	var n: int = 0
	var full: float = _hero.run_speed()
	while n < 40 and _hero.velocity.x > -full + 0.5:
		await _wait(1)
		n += 1
	Input.action_release(&"move_left")
	print("R13B START AFTER A TURN: %d ticks" % n)
	assert_int(n).override_failure_message("start took %d ticks" % n).is_between(7, 9)


## The skid drawing must end with the turn: at full speed the other way he runs, he does not slide on a braking pose.
func test_the_skid_drawing_ends_with_the_turn() -> void:
	_spawn()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	await _wait(10)
	Input.action_press(&"move_right")
	await _wait(40)
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	var skid: int = 0
	for t: int in 20:
		await _wait(1)
		if String(v.get(&"_shown_clip")) == "skid":
			skid += 1
	Input.action_release(&"move_left")
	print("R13B SKID ON A TURN: %d ticks" % skid)
	assert_int(skid).override_failure_message("skid showed %d ticks" % skid).is_between(2, 7)


func test_the_back_pedal_boot_travels_forward_in_the_drawing() -> void:
	for clip: String in ["bow_run_aim_back", "magic_run_aim_back"]:
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + clip + ".json")) as Dictionary
		var feet: Array = js["front_foot_x"] as Array
		var fwd: int = 0
		var bwd: int = 0
		for i: int in feet.size():
			var d: float = float(feet[(i + 1) % feet.size()]) - float(feet[i])
			if absf(d) > 12.0:
				continue  # a new step
			if d > 0.0:
				fwd += 1
			elif d < 0.0:
				bwd += 1
		assert_int(fwd).override_failure_message("%s: boot forward %d, backward %d" % [clip, fwd, bwd]).is_greater(bwd)


func test_a_running_cast_never_shows_its_forward_drawing_on_a_back_pedal() -> void:
	_spawn()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	await _wait(4)
	_hero.velocity.x = -240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"magic_cast_r_run", 0))).is_equal("magic_run_aim_back")


## The finale clips (R13_CONTRACTS 6): each clip that has landed has a whole strip with hard alpha, and its move state plays it.
func test_each_landed_finale_clip_is_whole_and_its_state_plays_it() -> void:
	_spawn()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	await _wait(2)
	_hero.global_position = Vector2(0, FLOOR_Y - 200.0)
	await _wait(2)
	var seen: int = 0
	for c: StringName in HeroPLVisual.R13_FINALE_CLIPS:
		if not FileAccess.file_exists(CLIP_DIR + String(c) + ".json"):
			continue
		seen += 1
		var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + String(c) + ".json")) as Dictionary
		var tex: Texture2D = load("res://assets/approved/hero_pl/" + String(c) + ".png") as Texture2D
		var cw: int = int((js["cell"] as Array)[0])
		var n: int = (js["holds"] as Array).size()
		assert_int(tex.get_width()).override_failure_message("%s strip" % c).is_equal(cw * n)
		var img: Image = tex.get_image()
		for i: int in n:
			var solid: int = 0
			for y: int in img.get_height():
				for x: int in cw:
					var a: float = img.get_pixel(i * cw + x, y).a
					assert_bool(a == 0.0 or a == 1.0).override_failure_message("%s drawing %d alpha %f" % [c, i, a]).is_true()
					if a == 1.0:
						solid += 1
			assert_int(solid).override_failure_message("%s drawing %d: %d solid px" % [c, i, solid]).is_greater(200)
		_hero.set(&"move_state", c)
		assert_str(String(v.call(&"_r12_move_clip", false))).override_failure_message("state %s" % c).is_equal(String(c))
	_hero.set(&"move_state", &"")
	assert_int(seen).override_failure_message("no finale clip has landed").is_greater(0)


## Item 6: the bow's up-forward and down-forward bands run their legs on a forward run; a back-pedal keeps the standing drawing.
func test_the_up_and_down_bow_bands_run_forward_and_stand_backward() -> void:
	_spawn()
	var v: HeroPLVisual = _hero.visual as HeroPLVisual
	await _wait(4)
	_hero.velocity.x = 240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_draw_upfwd", 2))).is_equal("bow_run_aim_upfwd")
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_loose_downfwd", 1))).is_equal("bow_run_aim_downfwd")
	_hero.velocity.x = -240.0 * float(_hero.facing)
	assert_str(String(v.call(&"_r12_aim_clip", &"bow_draw_upfwd", 2))).is_equal("bow_run_aim_back_upfwd")  # Run 21 A: the band back-pedals (RETIRE_LIST R21-A2)

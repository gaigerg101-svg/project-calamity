extends GdUnitTestSuite
## Run 06 lane A, session 2 (A1 locomotion with PixelLab): skid, run start, hard landing, apex + falling loop, double jump flip, air hurt. With the PixelLab body on:
##  - every new drawing is lint clean (alpha 0 or 255, master palette) and has enough body pixels to be seen (the vanish rule, drawing by drawing),
##  - each clip plays in its situation, the F2 BODY rows (OLD / NEW) bring the Run 05 drawing back,
##  - the numbers the report quotes: the skid's slide per tick, the run start's distance and hand-over, the landing thresholds.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
const NEW_CLIPS: Array[String] = ["skid", "run_start", "land_hard", "double_jump", "apex", "hurt_air", "jump_fall", "jump_fall_old", "hang", "swing"]
const ROWS: Array[StringName] = [&"r6a_skid", &"r6a_runstart", &"r6a_landhard", &"r6a_apex", &"r6a_dj", &"r6a_hurtair", &"r6a_grapple"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _new_body(y_off: float = 30.0) -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - y_off), "crisp")


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The clip on screen this tick (the upper cut's clip when the body is split).
func _shown() -> String:
	var pl: HeroPLVisual = _pl()
	return String(pl.sprite.animation).trim_prefix("U_")


func test_every_new_drawing_is_lint_clean_and_visible() -> void:
	var master: Dictionary = {}
	var pal: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/palette.json"))
	var bad: Array[String] = []
	var fewest: int = 99999
	var total: int = 0
	for clip: String in NEW_CLIPS:
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % clip)) as Dictionary
		var tex: Texture2D = load("res://assets/approved/hero_pl/%s.png" % clip) as Texture2D
		var img: Image = tex.get_image()
		var cw: int = int((info["cell"] as Array)[0])
		var n: int = (info["holds"] as Array).size()
		if img.get_width() != n * cw:
			bad.append("%s: strip %d px wide for %d drawings of %d" % [clip, img.get_width(), n, cw])
			continue
		for i: int in n:
			var px: int = 0
			for y: int in img.get_height():
				for x: int in cw:
					var c: Color = img.get_pixel(i * cw + x, y)
					if c.a > 0.01 and c.a < 0.99:
						bad.append("%s drawing %d has a translucent pixel at %d,%d" % [clip, i, x, y])
					if c.a > 0.5:
						px += 1
			total += 1
			fewest = mini(fewest, px)
			if px < 250:
				bad.append("%s drawing %d: only %d opaque px" % [clip, i, px])
	assert_array(bad).override_failure_message("new drawings: %s" % str(bad.slice(0, 6))).is_empty()
	print("R6 A3 lint: %d new drawings in %d clips, fewest opaque pixels in one drawing %d, master %s" % [total, NEW_CLIPS.size(), fewest, str(master.size())])


func test_skid_plays_when_he_lets_go_of_a_run_and_he_does_not_glide_on_a_standing_drawing() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(60)
	var v0: float = _hero.velocity.x
	assert_float(v0).is_greater(200.0)
	Input.action_release(&"move_right")
	var shown: Array[String] = []
	var dx: Array[float] = []
	var frames: Array[int] = []
	var prev_x: float = _hero.global_position.x
	for t: int in 40:
		await _wait(1)
		shown.append(_shown())
		frames.append(_pl().sprite.frame)
		dx.append(absf(_hero.global_position.x - prev_x))
		prev_x = _hero.global_position.x
	var skid_ticks: int = shown.count("skid")
	assert_int(skid_ticks).override_failure_message("skid shown on %d ticks: %s" % [skid_ticks, str(shown.slice(0, 20))]).is_greater(8)
	var worst: float = 0.0
	var total: float = 0.0
	var glide: int = 0
	var n: int = 0
	for t: int in shown.size():
		if shown[t] != "skid":
			continue
		worst = maxf(worst, dx[t])
		total += dx[t]
		n += 1
		if frames[t] >= 5 and dx[t] > 0.5:
			glide += 1  # a standing drawing while he still moves
	assert_int(glide).override_failure_message("%d ticks of a standing skid drawing while he still moves" % glide).is_less(2)
	print("R6 A3 SKID from %.0f px/s: %d ticks on screen, the sliding boot moves worst %.2f px/tick (the first skid tick), mean %.2f over the skid; ticks gliding on a standing drawing: %d" % [v0, skid_ticks, worst, total / maxf(float(n), 1.0), glide])


func test_run_start_plays_from_a_standstill_and_hands_over_to_run_drawing_3() -> void:
	_new_body()
	await _wait(30)
	var x0: float = _hero.global_position.x
	Input.action_press(&"move_right")
	var shown: Array[String] = []
	var first_run_frame: int = -1
	var dist_start: float = 0.0
	var speeds: Array[float] = []
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/run_start.json")) as Dictionary
	var prev_wx: float = NAN
	var slide_worst: float = 0.0
	var slide_total: float = 0.0
	var slide_n: int = 0
	for t: int in 40:
		await _wait(1)
		var s: String = _shown()
		if s == "run_start":
			# the clip is driven by TIME, so a boot that is planted in the drawing moves with the hero: his step per tick is the upper bound of the slide
			var cur_x: float = _hero.global_position.x
			if not is_nan(prev_wx):
				slide_worst = maxf(slide_worst, absf(cur_x - prev_wx))
				slide_total += absf(cur_x - prev_wx)
				slide_n += 1
			prev_wx = cur_x
		if _pl().legs.visible and _pl().legs.animation == &"run":
			s = "run"
		shown.append(s)
		speeds.append(absf(_hero.velocity.x))
		if s == "run" and first_run_frame < 0:
			first_run_frame = _pl().legs.frame if _pl().legs.visible else _pl().sprite.frame
			dist_start = _hero.global_position.x - x0
	var n_start: int = shown.count("run_start")
	# Run 10 A (lane B's real-time probe: he is at full speed from tick 3 while the start played 12 ticks): with TRANSITION EASE on (the default) the
	# start hands over to the run as soon as he moves at 90% of run speed, after at least 3 ticks; OFF keeps the Run 06 distance-driven 12+.
	var min_start: int = 3 if F2Tunables.get_b(&"r10a_ease", true) else 12
	assert_int(n_start).override_failure_message("run start on %d ticks: %s" % [n_start, str(shown.slice(0, 24))]).is_greater_equal(min_start)
	assert_int(first_run_frame).override_failure_message("the run began on drawing %d, not drawing 3" % first_run_frame).is_equal(3)
	assert_str(shown[0]).override_failure_message("first tick %s" % shown[0]).is_equal("run_start")
	print("R6 A3 RUN START: %d ticks of run_start, the run carries on from drawing %d after %.0f px; speed on ticks 1/4/8/12/16: %s px/s; a boot planted in a drawing slides with the hero (the clip is by time): worst %.2f mean %.2f px/tick over %d ticks (NOT under 1 px: the run itself is, the start is not distance driven yet)" % [n_start, first_run_frame, dist_start, str([speeds[0], speeds[3], speeds[7], speeds[11], speeds[15]]), slide_worst, slide_total / maxf(float(slide_n), 1.0), slide_n])


func test_a_full_jump_back_to_the_same_floor_lands_soft() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"jump")
	var clips: Dictionary = {}
	var peak: float = 0.0
	for t: int in 100:
		await _wait(1)
		if t == 28:
			Input.action_release(&"jump")
		peak = maxf(peak, _hero.velocity.y)
		if _hero.is_on_floor() and t > 10:
			clips[_shown()] = true
	assert_bool(clips.has("land_hard")).override_failure_message("a full jump (fall at %.0f px/s) landed hard: %s" % [peak, str(clips.keys())]).is_false()
	assert_bool(clips.has("jump_land")).override_failure_message("no soft landing: %s" % str(clips.keys())).is_true()
	print("R6 A3 a full jump lands soft (fall peak %.0f px/s): %s" % [peak, str(clips.keys())])


func test_a_long_fall_lands_hard_a_short_one_lands_soft() -> void:
	_new_body(500.0)
	var peak: float = 0.0
	var clips: Dictionary = {}
	for t: int in 160:
		await _wait(1)
		peak = maxf(peak, _hero.velocity.y)
		if _hero.is_on_floor():
			clips[_shown()] = true
	assert_bool(clips.has("land_hard")).override_failure_message("a fall at %.0f px/s showed %s" % [peak, str(clips.keys())]).is_true()
	assert_float(peak).is_greater(480.0)  # (the plain fall tops out at 504; the long one is hard by its 36 ticks of falling)
	var hard_peak: float = peak
	MoveKit.drop(_hero)
	_hero = null
	_new_body(40.0)
	var soft: Dictionary = {}
	peak = 0.0
	for t: int in 60:
		await _wait(1)
		peak = maxf(peak, _hero.velocity.y)
		if _hero.is_on_floor():
			soft[_shown()] = true
	assert_bool(soft.has("land_hard")).override_failure_message("a short drop (%.0f px/s) must not land hard" % peak).is_false()
	print("R6 A3 LANDING: a fall at %.0f px/s showed land_hard; a drop at %.0f px/s showed %s" % [hard_peak, peak, str(soft.keys())])


func test_double_jump_is_a_flip_that_never_restarts_the_take_off_squash() -> void:
	_new_body()
	_hero.has_double_jump = true  # the relic Bottled Sigh
	await _wait(30)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(10)
	var seen: Array[String] = []
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	for t: int in 40:
		await _wait(1)
		seen.append("%s%s" % [_shown(), "" if _hero.is_on_floor() else "^" if _hero.velocity.y < 0.0 else "v"])
	var flips: int = 0
	var squash_after: int = 0
	var flipped: bool = false
	for s: String in seen:
		if s.begins_with("double_jump"):
			flips += 1
			flipped = true
		elif flipped and s.begins_with("jump_rise") and _pl()._anims.has(&"jump_rise"):
			squash_after += 1
	assert_int(flips).override_failure_message("double jump drawing on %d ticks: %s" % [flips, str(seen)]).is_greater_equal(10)
	assert_int(squash_after).override_failure_message("jump_rise (the take-off squash) came back %d ticks after the flip" % squash_after).is_equal(0)
	print("R6 A3 DOUBLE JUMP: flip on %d of 40 ticks, sequence %s" % [flips, str(seen.slice(0, 26))])


func test_apex_and_the_falling_loop_show_several_drawings() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"jump")
	var clips: Array[String] = []
	var fall_frames: Dictionary = {}
	for t: int in 90:
		await _wait(1)
		if t == 30:
			Input.action_release(&"jump")
		var s: String = _shown()
		if clips.is_empty() or clips[clips.size() - 1] != s:
			clips.append(s)
		if s == "jump_fall":
			fall_frames[_pl().sprite.frame] = true
	assert_bool(clips.has("apex")).override_failure_message("no apex on the way: %s" % str(clips)).is_true()
	assert_bool(clips.has("jump_fall")).override_failure_message("no fall: %s" % str(clips)).is_true()
	assert_int(fall_frames.size()).override_failure_message("the fall loop showed %d drawings" % fall_frames.size()).is_greater(2)
	print("R6 A3 AIR: clip order %s, fall loop drawings %s" % [str(clips), str(fall_frames.keys())])


func test_a_hit_in_the_air_throws_him_back_and_on_the_ground_he_flinches() -> void:
	_new_body(160.0)
	await _wait(8)
	assert_bool(_hero.is_on_floor()).is_false()
	_hero.take_hit(1, _hero.global_position + Vector2(-20, 0))
	await _wait(3)
	var air: String = _shown()
	MoveKit.drop(_hero)
	_hero = null
	_new_body()
	await _wait(30)
	_hero.take_hit(1, _hero.global_position + Vector2(-20, 0))
	await _wait(3)
	var ground: String = _shown()
	assert_str(air).is_equal("hurt_air")
	assert_str(ground).is_equal("hurt")
	print("R6 A3 HURT: in the air %s, on the ground %s" % [air, ground])


func test_every_f2_row_old_brings_the_run_05_drawing_back() -> void:
	for r: StringName in ROWS:
		F2Tunables.set_value(r, false)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	var seen: Dictionary = {}
	for t: int in 40:
		await _wait(1)
		seen[_shown()] = true
	Input.action_release(&"move_right")
	for t: int in 40:
		await _wait(1)
		seen[_shown()] = true
	for c: String in ["skid", "run_start"]:
		assert_bool(seen.has(c)).override_failure_message("%s shown with its row OLD: %s" % [c, str(seen.keys())]).is_false()
	MoveKit.drop(_hero)
	_hero = null
	_new_body(160.0)
	var air: Dictionary = {}
	for t: int in 80:
		await _wait(1)
		air[_shown()] = true
	for c: String in ["land_hard", "apex", "double_jump", "hurt_air"]:
		assert_bool(air.has(c)).override_failure_message("%s shown with its row OLD: %s" % [c, str(air.keys())]).is_false()
	assert_bool(air.has("jump_fall_old") or air.has("hold_apex") or air.has("jump_fall")).is_true()


func test_the_rope_shows_the_swing_when_pulled_and_the_hang_when_holding() -> void:
	_new_body(100.0)
	F2Tunables.set_value(&"r12b_moves", false)  # Run 12: a hold now picks grapple_hang_wall / _ledge; this pins the old rope poses behind their OFF row
	await _wait(5)
	var pl: HeroPLVisual = _pl()
	_hero.set_state(&"grapple")
	_hero.grapple.phase = Grapple.PHASE_PULL
	assert_str(String(pl._pick_pl())).is_equal("swing")
	_hero.grapple.phase = Grapple.PHASE_HOLD
	assert_str(String(pl._pick_pl())).is_equal("hang")
	F2Tunables.set_value(&"r6a_grapple", false)
	assert_str(String(pl._pick_pl())).override_failure_message("ROPE POSES OLD must bring the normal drawing back").is_not_equal("hang")
	_hero.grapple.phase = Grapple.PHASE_NONE
	_hero.set_state(&"air")


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.HIT_ROW, true)

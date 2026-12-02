extends GdUnitTestSuite
## Run 06 lane A (V3_RUN_06.md rules 16, 17, 18). With the PixelLab body on:
##  1. TWO LAYERS: while he runs and swings hit 1 (or hit 2, or an air hit) the legs layer keeps the run (its drawing changes, its speed is his speed) and the upper
##     layer shows the swing's cut drawing. His speed never drops (momentum). A committed move (hit 3) plants: speed 0 within 6 ticks, the legs show the run slowing
##     down, then one full drawing.
##  2. DISTANCE-DRIVEN FEET: at the Crisp run speed the planted boot's world x changes by under 1 px per tick inside a stance (a number is printed for OLD and NEW).
##  3. AIM ONLY WHEN AIMED: he faces where he moves; an attack press goes toward the mouse (up slash for a steep mouse, facing flips for one press) and he faces his
##     movement again after it.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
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


func _new_body(weapon: StringName = &"ferrum") -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	F2Tunables.set_value(&"r7a_attack_body", false)  # Run 07 A: these tests pin the Run 06 upper / legs split, which is F2 BODY > ATTACK BODY = OLD now
	F2Tunables.set_value(R35Combat.STILL_ROW, false)  # Run 35 C: hit 3 plants only with R35 MELEE STILL OFF (= v3-r34-final)
	F2Tunables.set_value(&"r7a_keep_momentum", false)  # ... and hit 3's plant, which GG's "momentum should not stop with melee" (9 Nov) turned off by default (F2 BODY > ATTACK KEEPS MOMENTUM)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", weapon)


func _pl() -> HeroPLVisual:
	return _hero.visual as HeroPLVisual


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _move_id() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running and _hero.combat.runner.data != null else ""


func test_running_swing_keeps_the_legs_running_and_his_speed() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	assert_float(v0).is_greater(200.0)
	Input.action_press(&"attack_a")
	var seen_swing: int = 0
	var legs_frames: Dictionary = {}
	var min_v: float = v0
	var bad: Array[String] = []
	for t: int in 40:
		await _wait(1)
		var id: String = _move_id()
		if id == "ferrum_slash_3_pl":
			break  # Run 07 A: the string is much faster now (hit 3 starts about tick 14) and hit 3 plants him on purpose
		if id == "ferrum_slash_1_pl" or id == "ferrum_slash_2_pl":
			seen_swing += 1
			var pl: HeroPLVisual = _pl()
			legs_frames[pl.legs.frame] = true
			min_v = minf(min_v, _hero.velocity.x)
			if not pl.legs.visible or pl.legs.animation != &"run":
				bad.append("t%d %s: legs visible %s animation %s" % [t, id, str(pl.legs.visible), pl.legs.animation])
			if not String(pl.sprite.animation).begins_with("U_sword_hit"):
				bad.append("t%d %s: the body shows %s" % [t, id, pl.sprite.animation])
	assert_int(seen_swing).is_greater(8)
	assert_array(bad).override_failure_message("a running swing must show the run on the legs and the cut on the upper layer: %s" % str(bad.slice(0, 4))).is_empty()
	assert_int(legs_frames.size()).override_failure_message("the legs showed %d run drawings in the swing (they must keep running)" % legs_frames.size()).is_greater(4)
	assert_float(min_v).override_failure_message("his speed fell to %.0f from %.0f during a light swing" % [min_v, v0]).is_greater(v0 * 0.95)
	print("R6 A1 running swing: %d swing ticks, %d run drawings on the legs, speed %.0f -> min %.0f px/s" % [seen_swing, legs_frames.size(), v0, min_v])


func test_air_swing_keeps_the_fall_legs() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"jump")
	await _wait(3)
	Input.action_release(&"jump")
	await _wait(14)
	Input.action_press(&"attack_a")
	var layered: int = 0
	for t: int in 20:
		await _wait(1)
		var id: String = _move_id()
		if id == "ferrum_air_slash_pl":
			if _pl().legs.visible and String(_pl().sprite.animation).begins_with("U_sword_air"):
				layered += 1
	assert_int(layered).override_failure_message("the air hit showed the layered body on %d ticks" % layered).is_greater(8)


func test_hit3_plants_with_the_legs_slowing_down() -> void:
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var v0: float = _hero.velocity.x
	Input.action_press(&"attack_a")
	var start_t: int = -1
	var speeds: Array[float] = []
	var full_seen: bool = false
	var legs_while_fast: int = 0
	for t: int in 150:
		await _wait(1)
		if _move_id() == "ferrum_slash_3_pl":
			if start_t < 0:
				start_t = t
			var k: int = t - start_t
			speeds.append(_hero.velocity.x)
			if k < 6 and absf(_hero.velocity.x) > HeroPLVisual.PLANT_MIN_SPEED and _pl().legs.visible:
				legs_while_fast += 1
			if k >= 7 and not _pl().legs.visible and String(_pl().sprite.animation) == "sword_hit3":
				full_seen = true
	Input.action_release(&"attack_a")
	assert_int(start_t).override_failure_message("hit 3 never started").is_greater(-1)
	assert_float(absf(speeds[6])).override_failure_message("speed on tick 6 of hit 3: %.0f (from %.0f), he must be planted" % [speeds[6], v0]).is_less(1.0)
	assert_float(absf(speeds[mini(9, speeds.size() - 1)])).is_less(1.0)  # Run 07 A: hit 3 repeats from frame 10 (a held string), so it has 10 to 13 ticks to read
	assert_bool(full_seen).override_failure_message("after the plant hit 3 shows its full drawing").is_true()
	assert_int(legs_while_fast).override_failure_message("while he is still sliding in, the legs layer must show the run slowing down").is_greater(1)
	print("R6 A1 hit 3 plant: %.0f px/s -> %s px/s over the first 7 ticks, legs layer on %d fast ticks" % [v0, str(speeds.slice(0, 7)), legs_while_fast])


## The planted boot (the rear foot of the stance, x from the strip JSON) in world x, per tick, over 60 ticks of a steady run.
func _foot_slide(new: bool, clip: StringName = &"run") -> Dictionary:
	F2Tunables.set_value(&"r6a_run_dist", new)
	F2Tunables.set_value(&"r6a_foot_lock", new)
	Hero.sprint_on()
	F2Tunables.set_value(&"r12a_sprint", clip == &"sprint")  # Run 12 A4: after 0.8 s the sprint replaces the run drawing; the run is measured with it OFF
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(45 if clip == &"run" else 80)
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/anim/hero_pl/%s.json" % clip)) as Dictionary
	var feet: Array = info["feet_x"] as Array
	var cell_w: int = int((info["cell"] as Array)[0])
	var group: Dictionary = {7: 0, 0: 0, 1: 0, 3: 1, 4: 1, 5: 1}  # drawing -> stance (2 and 6 are flight drawings, no planted boot)
	if clip == &"sprint":
		group = {}
		var stance: Array = info["stance"] as Array  # lane B: which step each drawing belongs to (feet_x is that step's planted boot)
		for i: int in stance.size():
			group[i] = int(stance[i])
	var prev_x: float = NAN
	var prev_g: int = -1
	var worst: float = 0.0
	var total: float = 0.0
	var n: int = 0
	var pl: HeroPLVisual = _pl()
	for t: int in 90:
		await _wait(1)
		var spr: AnimatedSprite2D = pl.legs if (pl.legs.visible and pl.legs.animation == clip) else pl.sprite
		if spr.animation != clip:
			prev_x = NAN
			continue
		var k: int = spr.frame
		if not group.has(k):
			prev_x = NAN
			continue
		var fx: float = float(feet[k])
		var lx: float = (float(cell_w) - 1.0 - fx) if spr.flip_h else fx
		var wx: float = spr.global_position.x + spr.offset.x - float(cell_w) * 0.5 + lx
		if not is_nan(prev_x) and int(group[k]) == prev_g:
			var s: float = absf(wx - prev_x)
			worst = maxf(worst, s)
			total += s
			n += 1
		prev_x = wx
		prev_g = int(group[k])
	Input.action_release(&"move_right")
	MoveKit.drop(_hero)
	_hero = null
	return {"worst": worst, "mean": total / maxf(float(n), 1.0), "n": n}


func test_foot_slide_run() -> void:
	var old: Dictionary = await _foot_slide(false)
	var nu: Dictionary = await _foot_slide(true)
	print("R6 A1 FOOT SLIDE of the planted boot, px per tick at the Crisp run speed: OLD (by time, Run 05) worst %.2f mean %.2f over %d ticks | NEW (by distance + foot lock) worst %.2f mean %.2f over %d ticks" % [
		float(old["worst"]), float(old["mean"]), int(old["n"]), float(nu["worst"]), float(nu["mean"]), int(nu["n"])])
	assert_int(int(nu["n"])).is_greater(20)
	assert_float(float(nu["mean"])).override_failure_message("mean foot slide %.2f px/tick (target under 1)" % float(nu["mean"])).is_less(1.0)
	assert_float(float(nu["worst"])).override_failure_message("worst foot slide %.2f px/tick" % float(nu["worst"])).is_less(float(old["worst"]))


## Run 12 A4: the sprint drawing's planted boot at 5 px a tick (limit 1.5 px a tick, Run 12 lead).
func test_foot_slide_sprint() -> void:
	var nu: Dictionary = await _foot_slide(true, &"sprint")
	print("R12A FOOT SLIDE sprint: worst %.2f mean %.2f px/tick over %d ticks" % [float(nu["worst"]), float(nu["mean"]), int(nu["n"])])
	assert_int(int(nu["n"])).is_greater(20)
	assert_float(float(nu["worst"])).is_less_equal(1.5)


func test_aim_only_when_aimed() -> void:
	_new_body()
	await _wait(30)
	var chest: Vector2 = InputSampler.CHEST
	# the mouse behind him, then a press: the swing faces the mouse; afterwards he faces his movement again
	_hero.input.mouse_override = _hero.global_position + chest + Vector2(-120.0, 0.0)
	await _wait(3)
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	assert_int(_hero.facing).override_failure_message("a press with the mouse behind him must face it (facing %d)" % _hero.facing).is_equal(-1)
	assert_str(_move_id()).is_equal("ferrum_slash_1_pl")
	await _wait(60)
	Input.action_press(&"move_right")
	await _wait(10)
	assert_int(_hero.facing).override_failure_message("after the swing he faces his movement (the mouse is still behind him)").is_equal(1)
	Input.action_release(&"move_right")
	await _wait(40)
	# the mouse steeply above him: the press is the up slash
	_hero.input.mouse_override = _hero.global_position + chest + Vector2(10.0, -120.0)
	await _wait(3)
	Input.action_press(&"attack_a")
	await _wait(3)
	Input.action_release(&"attack_a")
	assert_str(_move_id()).override_failure_message("a steep mouse above him sends the press up (move %s)" % _move_id()).is_equal("ferrum_up_slash_pl")
	await _wait(60)


## F2 BODY LAYERS OFF = Run 05: one full drawing per tick, no legs layer, no plant.
func test_layers_off_is_the_run_05_body() -> void:
	F2Tunables.set_value(&"r6a_layers", false)
	F2Tunables.set_value(&"r6a_run_dist", false)
	_new_body()
	await _wait(30)
	Input.action_press(&"move_right")
	await _wait(40)
	var pl: HeroPLVisual = _pl()
	assert_bool(pl.legs.visible).override_failure_message("OFF: running shows one full drawing").is_false()
	assert_str(String(pl.sprite.animation)).is_equal("run")
	Input.action_press(&"attack_a")
	var full_ticks: int = 0
	for t: int in 30:
		await _wait(1)
		if _move_id() == "ferrum_slash_1_pl" and not pl.legs.visible and String(pl.sprite.animation) == "sword_hit1":
			full_ticks += 1
	assert_int(full_ticks).override_failure_message("OFF: the swing is one full drawing (%d ticks)" % full_ticks).is_greater(5)  # Run 07 A: hit 1 chains into hit 2 on frame 7

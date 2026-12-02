extends GdUnitTestSuite
## Run 35 lane C item 2 (rule C2; GG, 18 Nov class playtest row 9: "shots fire the opposite way when the mouse is behind him; the weapon stays on one side").
## F2 FEEL > R35 FACE THE AIM: every swing, shot and cast goes toward the mouse. He turns to that side at the start of the move (his body does not move),
## keeps it for the move plus `r35c.face_hold_ticks`, then faces his own movement again. A projectile's velocity sign equals his facing at its spawn.
## The turn itself exists since Run 06 A (AIM ONLY WHEN AIMED); this suite pins it for the three weapons and tests the new hold. OFF = v3-r34-final exactly.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a", &"attack_b", &"dash", &"parry"]
const BEHIND: Vector2 = Vector2(-120.0, 0.0)

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	Projectile.clear_pool()
	Kit.reset_for_test()
	Kit.register_f2()
	Kit.force_active = 0  # outside BEGIN: every key owned (the dash test)
	R35Combat.register_f2()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	_hero = null
	Projectile.clear_pool()
	Kit.reset_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()  # forgets this suite's rows and values (nothing is left in the statics)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _new_hero(weapon: StringName) -> void:
	if is_instance_valid(_hero):
		_hero.input.mouse_override = null
		MoveKit.drop(_hero)
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 30.0), "crisp")
	_hero.combat.set_slot(&"a", weapon)
	await _wait(30)


## Keeps the mouse `rel` px from his chest (it follows him when he runs).
func _aim(rel: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + rel


func _first_hero_shot() -> Projectile:
	for p: Variant in Projectile._pool:
		if not is_instance_valid(p):
			continue
		var pr: Projectile = p as Projectile
		if pr.active and pr.team == &"hero":
			return pr
	return null


## One tap with the mouse behind him (standing, or running right for 30 ticks first). Returns the facing on the swing's first tick, the first shot's
## x velocity sign and its spawn side, his body's largest x change (standing only), and the facing per tick with the state per tick.
func _tap_behind(run: bool) -> Dictionary:
	_aim(BEHIND)
	if run:
		Input.action_press(&"move_right")
		await _wait(30)
	await _wait(3)
	var x0: float = _hero.global_position.x
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var out: Dictionary = {"face": 0, "shot": 0, "side": 0, "dx": 0.0, "faces": [] as Array[int], "attack": [] as Array[bool]}
	var faces: Array[int] = out["faces"] as Array[int]
	var atk: Array[bool] = out["attack"] as Array[bool]
	for i: int in 90:
		_aim(BEHIND)
		await _wait(1)
		if int(out["face"]) == 0 and _hero.state == &"attack":
			out["face"] = _hero.facing
		faces.append(_hero.facing)
		atk.append(_hero.state == &"attack")
		if not run:
			out["dx"] = maxf(float(out["dx"]), absf(_hero.global_position.x - x0))
		if int(out["shot"]) == 0:
			var pr: Projectile = _first_hero_shot()
			if pr != null:
				out["shot"] = 1 if pr.vel.x > 0.0 else (-1 if pr.vel.x < 0.0 else 0)
				out["side"] = 1 if pr.start_pos.x > _hero.global_position.x else (-1 if pr.start_pos.x < _hero.global_position.x else 0)
	return out


func test_every_weapon_turns_to_a_mouse_behind_him_and_never_fires_from_his_back() -> void:
	for w: StringName in [&"ferrum", &"sagitta", &"arcanum"]:
		for run: bool in [false, true]:
			await _new_hero(w)
			var r: Dictionary = await _tap_behind(run)
			var tag: String = "%s %s" % [String(w), "running right" if run else "standing"]
			assert_int(int(r["face"])).override_failure_message("%s: the swing faced %d, the mouse is behind him (-1)" % [tag, int(r["face"])]).is_equal(-1)
			if w != &"ferrum":
				assert_int(int(r["shot"])).override_failure_message("%s: the shot flew toward %d (want -1: toward the mouse)" % [tag, int(r["shot"])]).is_equal(-1)
				assert_int(int(r["side"])).override_failure_message("%s: the shot left from his %s side (want -1)" % [tag, "front" if int(r["side"]) > 0 else "back"]).is_equal(-1)
			if not run:
				assert_float(float(r["dx"])).override_failure_message("%s: turning moved his body %.2f px (want 0)" % [tag, float(r["dx"])]).is_equal(0.0)
			Input.action_release(&"move_right")


## ON: the aim side is kept for `face_hold_ticks` after the move, then he faces his movement. OFF: he faces his movement on the first free tick.
func _hold_after_move(on: bool) -> Dictionary:
	F2Tunables.set_value(R35Combat.FACE_ROW, on)
	await _new_hero(&"arcanum")
	var r: Dictionary = await _tap_behind(true)
	var faces: Array[int] = r["faces"] as Array[int]
	var atk: Array[bool] = r["attack"] as Array[bool]
	var end: int = -1
	for i: int in atk.size():
		if atk[i]:
			end = i
	assert_int(end).override_failure_message("the bolt never ran").is_greater(3)
	var kept: int = 0  # ticks after the move that he still faced the aim side
	for i: int in range(end + 1, faces.size()):
		if faces[i] == -1:
			kept += 1
		else:
			break
	return {"kept": kept, "end": end, "final": faces[faces.size() - 1]}


func test_the_aim_side_is_kept_after_the_move_then_he_faces_his_movement() -> void:
	var on: Dictionary = await _hold_after_move(true)
	var hold: int = R35Combat.face_hold_ticks()
	assert_int(int(on["kept"])).override_failure_message("ON: kept the aim side %d ticks after the move (want about %d)" % [int(on["kept"]), hold]).is_between(hold - 2, hold + 3)
	assert_int(int(on["final"])).override_failure_message("ON: 90 ticks later he must face his movement again").is_equal(1)


func test_off_side_faces_his_movement_on_the_first_free_tick() -> void:
	var off: Dictionary = await _hold_after_move(false)
	assert_int(int(off["kept"])).override_failure_message("OFF = Run 34: he faces his movement at once (kept %d ticks)" % int(off["kept"])).is_less_equal(1)
	assert_int(int(off["final"])).is_equal(1)


## Three taps 20 ticks apart, running right with the mouse behind him: ON he turns once and back once; OFF he flips back and forth between the taps.
func _flips_in_three_taps(on: bool) -> int:
	F2Tunables.set_value(R35Combat.FACE_ROW, on)
	await _new_hero(&"arcanum")
	_aim(BEHIND)
	Input.action_press(&"move_right")
	await _wait(30)
	var flips: int = 0
	var prev: int = _hero.facing
	for tap: int in 3:
		Input.action_press(&"attack_a")
		for i: int in 20:
			_aim(BEHIND)
			if i == 1:
				Input.action_release(&"attack_a")
			await _wait(1)
			if _hero.facing != prev:
				flips += 1
				prev = _hero.facing
	for i: int in 40:  # let the last hold run out
		_aim(BEHIND)
		await _wait(1)
		if _hero.facing != prev:
			flips += 1
			prev = _hero.facing
	return flips


func test_three_taps_with_the_mouse_behind_are_one_turn_there_and_one_back() -> void:
	var on: int = await _flips_in_three_taps(true)
	assert_int(on).override_failure_message("ON: %d facing changes over three taps (want 2: there and back)" % on).is_less_equal(2)


func test_off_side_flips_between_the_taps() -> void:
	var off: int = await _flips_in_three_taps(false)
	assert_int(off).override_failure_message("OFF = Run 34: he flips between the taps (%d changes)" % off).is_greater_equal(4)


func test_a_dash_frees_the_hold() -> void:
	F2Tunables.set_value(R35Combat.FACE_ROW, true)
	await _new_hero(&"arcanum")
	var r: Dictionary = await _tap_behind(true)
	assert_int(int(r["face"])).is_equal(-1)
	_aim(BEHIND)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	await _wait(18)
	Input.action_release(&"move_right")
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	await _wait(2)
	Input.action_release(&"dash")
	assert_int(_hero.combat.r35_face_side).override_failure_message("a dash must free the aim hold").is_equal(0)
	assert_int(_hero.facing).override_failure_message("the dash goes the way he pressed").is_equal(1)

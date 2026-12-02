extends GdUnitTestSuite
## Night 02 A5 (GG note 1, "expressive in every state"): the wings' glide and the grapple swing have their own drawings
## (data/anim/hero_locomotion.json "glide", "swing_fast", "swing_hang"; before, the glide reused the fall drawing and the
## swing the apex). Measured on the real hero with injected input: which legs drawing is up, read from the visual's debug_state().

const FLOOR_Y: float = MoveKit.FLOOR_Y  ## 448
const CHEST_Y: float = FLOOR_Y - 30.0
const RIG_UPPER: String = "res://assets/approved/hero_rig/upper.json"
const RIG_LEGS: String = "res://assets/approved/hero_rig/legs.json"

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"grapple_style", 1.0)  # Run 07 main: these cases test the Run 03 / Run 06 grapple (GRAPPLE STYLE 1); TERRARIA is r7_main_grapple_test
	F2Tunables.set_value(&"r3_air_legs", false)  # Run 03 A1: this test is about the old drawings (the new air legs have their own test: r3_a1_test)
	F2Tunables.set_value(&"r3_dash_pose", false)
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab_free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _anim() -> String:
	return String((_hero.visual as HeroRigVisual).debug_state()["anim"])


## A hero high above the floor in the air, falling, with the wings.
func _faller() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y - 600.0), "crisp")
	_hero.relics.set_from(["wings"])


func _json(path: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d as Dictionary


func test_the_sheets_have_the_glide_and_both_swing_drawings_for_every_weapon_in_hand() -> void:
	var legs: Dictionary = (_json(RIG_LEGS)["animations"] as Dictionary)
	var upper: Dictionary = (_json(RIG_UPPER)["animations"] as Dictionary)
	for a: String in ["glide", "swing_fast", "swing_hang"]:
		assert_bool(legs.has(a)).override_failure_message("legs sheet has no %s" % a).is_true()
		assert_bool(upper.has(a)).override_failure_message("upper sheet has no %s" % a).is_true()
		for suffix: String in ["~bow", "~dag", "~none"]:
			assert_bool(upper.has(a + suffix)).override_failure_message("upper sheet has no %s%s (the weapon put away)" % [a, suffix]).is_true()
	assert_int(int((legs["glide"] as Dictionary)["count"])).is_equal(4)
	assert_int(int((legs["swing_fast"] as Dictionary)["count"])).is_equal(2)
	assert_int(int((legs["swing_hang"] as Dictionary)["count"])).is_equal(2)


func test_the_glide_has_its_own_drawing_while_jump_is_held_and_the_fall_comes_back_without_it() -> void:
	_faller()
	await _wait(2)
	_hero.set_state(&"air")
	_hero.velocity = Vector2.ZERO
	await _wait(6)
	assert_str(_anim()).override_failure_message("a free fall shows %s" % _anim()).is_equal("fall")
	Input.action_press(&"jump")
	await _wait(8)
	assert_bool(_hero.is_gliding()).is_true()
	assert_str(_anim()).override_failure_message("a glide shows %s" % _anim()).is_equal("glide")
	for i: int in 40:  # the whole glide: the drawing does not flicker back to the fall
		await _wait(1)
		assert_str(_anim()).is_equal("glide")
	Input.action_release(&"jump")
	await _wait(6)
	assert_bool(_hero.is_gliding()).is_false()
	assert_str(_anim()).override_failure_message("after letting go: %s" % _anim()).is_equal("fall")


func test_the_glide_drawing_needs_the_wings_and_the_f2_switch() -> void:
	_faller()
	await _wait(2)
	_hero.set_state(&"air")
	_hero.velocity = Vector2.ZERO
	await _wait(8)  # past the coyote window: a jump press now is the glide, not a jump
	Input.action_press(&"jump")
	await _wait(10)
	assert_str(_anim()).is_equal("glide")
	F2Tunables.set_value(&"a5_glide_swing_art", false)  # OFF: the fall drawing, the glide itself still works
	await _wait(6)
	assert_bool(_hero.is_gliding()).is_true()
	assert_str(_anim()).override_failure_message("switch off shows %s" % _anim()).is_not_equal("glide")
	F2Tunables.set_value(&"a5_glide_swing_art", true)
	F2Tunables.set_value(SkillTree.ALL_ID, false)  # the skill locked: no glide, no glide drawing
	await _wait(8)
	assert_bool(_hero.is_gliding()).is_false()
	assert_str(_anim()).is_not_equal("glide")


func test_a_rising_jump_never_shows_the_glide() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["wings"])
	await _wait(10)
	Input.action_press(&"jump")
	var rising: int = 0
	for i: int in 30:
		await _wait(1)
		if _hero.velocity.y < -80.0:
			rising += 1
			assert_str(_anim()).override_failure_message("rising shows %s" % _anim()).is_not_equal("glide")
	assert_int(rising).is_greater(5)


## Hooks a ceiling up and to the side and waits for the swing to start. Same set-up as a2_grapple_test.
func _swing() -> bool:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	_hero.grapple.aim_point = Vector2(90.0, 330.0)
	MoveKit.box(_hero.get_parent(), Rect2(40, 300, 160, 20))  # a ceiling, underside at y 320
	await _wait(2)
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")
	for t: int in 120:
		await _wait(1)
		if _hero.grapple.swinging:
			return true
	return false


func test_a_swing_leans_in_when_it_is_fast_and_hangs_at_the_ends_of_the_arc() -> void:
	assert_bool(await _swing()).override_failure_message("never swung").is_true()
	var fast_at: float = F2Tunables.get_f(&"a5_swing_lean_speed", 1.5)
	var seen: Dictionary = {}
	var faces: Dictionary = {}
	Input.action_press(&"move_right")  # pump it
	for t: int in 220:
		await _wait(1)
		if not _hero.grapple.swinging:
			break
		var w: float = absf(_hero.grapple.swing_omega)
		var a: String = _anim()
		seen[a] = int(seen.get(a, 0)) + 1
		# the drawing agrees with the speed, within a tick or two of lag and the hysteresis band
		if a == "swing_fast":
			assert_float(w).override_failure_message("swing_fast at %.2f rad/s" % w).is_greater(fast_at * 0.75 - 1.0)
		elif a == "swing_hang":
			assert_float(w).override_failure_message("swing_hang at %.2f rad/s" % w).is_less(fast_at + 1.0)
		else:
			fail("the swing shows %s" % a)
		if absf(_hero.grapple.swing_omega) > 0.5:  # he faces where the swing goes
			faces[_hero.facing] = true
	Input.action_release(&"move_right")
	assert_bool(seen.has("swing_fast")).override_failure_message("never leaned in: %s" % str(seen)).is_true()
	assert_bool(seen.has("swing_hang")).override_failure_message("never hung: %s" % str(seen)).is_true()
	assert_bool(faces.has(1) and faces.has(-1)).override_failure_message("a swing goes both ways: %s" % str(faces)).is_true()


func test_the_swing_drawing_is_off_with_the_f2_switch_and_a_hang_with_no_rope_keeps_the_old_drawing() -> void:
	assert_bool(await _swing()).is_true()
	await _wait(6)
	var a: String = _anim()
	assert_bool(a == "swing_fast" or a == "swing_hang").is_true()
	F2Tunables.set_value(&"a5_glide_swing_art", false)
	await _wait(6)
	assert_bool(not _anim().begins_with("swing_")).override_failure_message("switch off shows %s" % _anim()).is_true()
	Input.action_release(&"jump")
	after_test()
	before_test()
	# rope length 0: the old hang (the apex drawing), no swing drawings
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	F2Tunables.set_value(&"grapple_swing_len", 0.0)
	_hero.relics.set_from(["line"])
	_hero.grapple.aim_point = Vector2(90.0, 330.0)
	MoveKit.box(_hero.get_parent(), Rect2(40, 300, 160, 20))
	await _wait(2)
	Input.action_press(&"grapple")
	await _wait(2)
	Input.action_release(&"grapple")
	await _wait(60)
	assert_bool(_hero.grapple.swinging).is_false()
	assert_bool(not _anim().begins_with("swing_")).override_failure_message("a plain hang shows %s" % _anim()).is_true()


# ------------------------------------------------------------------ the daggers' dive stab and dash-through (data/anim/hero_umbra_moves.json)
const LAB: String = "res://rooms/combat/combat_lab.tscn"
const LAB_FLOOR_Y: float = 320.0
var _lab: Node


func _lab_hero() -> Hero:
	HeroCombat.showcase_only = false
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, LAB_FLOOR_Y)
	_hero.combat.set_slot(&"a", &"umbra")
	F2Tunables.set_value(&"mana_regen", 0.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
	return _hero


func _lab_free() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	_hero = null
	HeroCombat.showcase_only = false
	Projectile.clear_pool()


## Runs the move that is running now to its end and returns [[runner frame, upper drawing, upper frame, legs visible] ...] for every tick.
func _record_move(id: String, max_ticks: int = 60) -> Array:
	var rows: Array = []
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	for i: int in max_ticks:
		await _wait(1)
		if not _hero.combat.runner.running or String(_hero.combat.runner.data.id) != id:
			if not rows.is_empty():
				break
			continue
		var ds: Dictionary = rv.debug_state()
		rows.append([_hero.combat.runner.frame, String(ds["upper"]), int(ds["upper_frame"]), rv.legs.visible])
	return rows


func test_the_dagger_dive_stab_has_its_own_three_drawings_over_the_move() -> void:
	_lab_hero()
	await _wait(8)
	_hero.position = Vector2(200.0, LAB_FLOOR_Y - 90.0)
	_hero.velocity = Vector2(0.0, 300.0)
	_hero.set_state(&"air")
	Input.action_press(&"move_down")
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var rows: Array = await _record_move("umbra_dive", 40)
	Input.action_release(&"move_down")
	assert_int(rows.size()).override_failure_message("the dive never ran").is_greater(8)
	var d: AttackData = load("res://data/attacks/umbra_dive.tres") as AttackData
	var seen: Dictionary = {}
	for r: Array in rows:
		var f: int = int(r[0])
		assert_str(String(r[1])).override_failure_message("frame %d shows %s, not the dive drawing" % [f, str(r[1])]).is_equal("dive_stab")
		assert_bool(bool(r[3])).override_failure_message("the legs are hidden under the dive").is_true()
		var want: int = 0 if f < d.startup_f else (1 if f < d.startup_f + d.active_f else 2)
		seen[int(r[2])] = true
		# the drawing is the move's own (a tick of lag at a seam is fine)
		assert_bool(absi(int(r[2]) - want) <= 1).override_failure_message("frame %d shows drawing %d, want %d" % [f, int(r[2]), want]).is_true()
	assert_bool(seen.has(0) and seen.has(1)).override_failure_message("drawings seen %s" % str(seen.keys())).is_true()
	_lab_free()


func test_the_dagger_dash_through_has_its_own_four_drawings_and_the_legs_keep_moving() -> void:
	_lab_hero()
	await _wait(8)
	_hero.position = Vector2(100.0, LAB_FLOOR_Y)
	_hero.facing = 1
	Input.action_press(&"move_right")
	Input.action_press(&"dash")
	await _wait(1)
	Input.action_release(&"dash")
	await _wait(1)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var rows: Array = await _record_move("umbra_dash", 40)
	Input.action_release(&"move_right")
	assert_int(rows.size()).override_failure_message("the dash-through never ran").is_greater(10)
	var seen: Dictionary = {}
	for r: Array in rows:
		assert_str(String(r[1])).override_failure_message("frame %d shows %s" % [int(r[0]), str(r[1])]).is_equal("dash_through")
		assert_bool(bool(r[3])).override_failure_message("the legs are hidden under the dash-through").is_true()
		seen[int(r[2])] = true
	assert_bool(seen.has(0) and seen.has(1) and seen.has(3)).override_failure_message("drawings seen %s" % str(seen.keys())).is_true()
	_lab_free()

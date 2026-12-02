extends GdUnitTestSuite
## Run 07 B, GG's four notes after playing the B1 casts (9 Nov):
##   1. the running cast's legs moved too fast: the clip now steps its legs once per 2.4 ticks, the run's own cadence (data check on the clip),
##   2. right click = one long beam to the screen edge: a tap fires the full beam too, walls do not stop it (F2 BEAM rows keep the old behaviour),
##   3. a soft landing kicks up no dust (only the hard landing does),
##   4. the glide has a gold aura (behind him) and costs mana (F2 MANA > GLIDE MANA / S); at 0 mana he falls normally.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CLIP_DIR: String = "res://data/anim/hero_pl/"
const ACTIONS: Array[StringName] = [&"jump", &"move_right", &"move_left", &"attack_a", &"attack_b", &"dash"]

var _hero: Hero


func before_test() -> void:
	Loadout.reset_to_defaults()
	Loadout.persist = false
	F2Tunables.clear_for_test()
	R34Feel.register_f2()
	F2Tunables.set_value(WingFlightFx.ROW, false)  # Run 35: this suite pins Run 34's glide look (the wind aura); R35 WINGS replaces it for a winged glide
	HeroHud.enabled = false
	AccessoryFx.spawned.clear()


func after_test() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena(at: Vector2 = Vector2(0, FLOOR_Y)) -> Hero:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	_hero = MoveKit.arena(get_tree(), at, "crisp")
	return _hero


func _beam_hero() -> Hero:
	_arena()
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", &"arcanum")
	return _hero


func _fire(aim: int, id: StringName = &"arcanum_beam") -> void:
	_hero.combat.aim_index = aim
	var origin: Vector2 = _hero.global_position + Vector2(10.0, -30.0)
	_hero.combat._fire_beam(_hero.combat.attacks[id] as AttackData, origin, 1)


# ------------------------------------------------------------------ 1: the running cast's legs
func test_the_running_cast_steps_its_legs_once_per_two_and_a_half_ticks_like_the_run() -> void:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLIP_DIR + "magic_cast_r_run.json")) as Dictionary
	var holds: Array = js["holds"] as Array
	var frames: Array[int] = []  # the take frame each drawing was cut from
	for d: Dictionary in (js["drawings"] as Array):
		var src: String = String(d["src"])
		frames.append(int(src.get_file().get_basename().trim_prefix("f")))
	var per_tick: Array[int] = []
	for i: int in holds.size():
		for k: int in int(holds[i]):
			per_tick.append(frames[i])
	var steps: int = 0
	for t: int in range(1, mini(per_tick.size(), 13)):
		if per_tick[t] != per_tick[t - 1]:
			steps += 1
			assert_int(absi(per_tick[t] - per_tick[t - 1])).override_failure_message("a take drawing was skipped at tick %d (%s)" % [t + 1, frames]).is_equal(1)
	# his real run steps 8 drawings per 76 px: one per 2.4 ticks at 4 px per tick = 5 steps in 12 ticks. The old cast took 7 steps in 12 ticks
	assert_int(steps).override_failure_message("%d leg steps in the first 12 ticks (the run: 5): %s" % [steps, frames]).is_less_equal(5)
	assert_int(int(js["ticks"])).is_equal(15)  # the bolt's cadence is unchanged
	assert_int(int(js["release"])).is_equal(2)  # the shot still leaves on tick 5, on the drawing with the arm out


# ------------------------------------------------------------------ 2: one long beam
func test_a_tap_fires_the_full_length_beam_too() -> void:
	_beam_hero()
	await _wait(2)
	_fire(8, &"arcanum_beam")
	var full: float = float(_hero.combat.last_beam["length"])
	_fire(8, &"arcanum_beam_small")
	var tap: float = float(_hero.combat.last_beam["length"])
	assert_float(full).override_failure_message("the full beam is %.1f px: it must reach the screen edge" % full).is_greater(300.0)
	assert_float(tap).override_failure_message("a tap beam is %.1f px, the full one %.1f" % [tap, full]).is_equal_approx(full, 1.0)
	# the old behaviour is one switch away: a short charge is the SMALL BEAM SHARE of the full beam again
	F2Tunables.set_value(&"r7b_beam_tap_full", false)
	F2Tunables.set_value(&"a3_beam_small", 0.5)
	_fire(8, &"arcanum_beam_small")
	assert_float(float(_hero.combat.last_beam["length"])).is_equal_approx(full * 0.5, 2.0)


func test_the_beam_goes_through_walls_to_the_screen_edge_and_hits_what_is_behind_them() -> void:
	_beam_hero()
	MoveKit.box(_hero.get_parent(), Rect2(200, -1400, 80, 2800))  # a tall wall 200 px to the right
	var dummy: StrawDummy = StrawDummy.new()
	dummy.position = Vector2(300, FLOOR_Y)  # behind the wall
	_hero.get_parent().add_child(dummy)
	await _wait(2)
	var h0: int = dummy.hit_count
	_fire(7)  # nearly level
	await _wait(6)
	var beam: Dictionary = _hero.combat.last_beam
	assert_bool(bool(beam["wall"])).override_failure_message("the wall stopped the beam: %s" % beam).is_false()
	assert_float(float(beam["length"])).override_failure_message("beam %.1f px" % float(beam["length"])).is_greater(300.0)
	assert_int(dummy.hit_count - h0).override_failure_message("the dummy behind the wall was not hit").is_greater_equal(1)
	# BEAM STOPS AT WALLS ON: the Run 03 beam (it stops on the wall face, the dummy behind it is safe)
	F2Tunables.set_value(&"r7b_beam_walls", true)
	h0 = dummy.hit_count
	_fire(7)
	await _wait(6)
	assert_bool(bool(_hero.combat.last_beam["wall"])).is_true()
	assert_float(float(_hero.combat.last_beam["length"])).is_less(200.0)
	assert_int(dummy.hit_count - h0).is_equal(0)


func test_the_beam_is_one_unbroken_row_of_pieces_to_the_edge() -> void:
	_beam_hero()
	await _wait(2)
	_fire(8)
	var beam: Dictionary = _hero.combat.last_beam
	var pieces: Array[Dictionary] = beam["pieces"] as Array[Dictionary]
	var at: float = 0.0
	for pc: Dictionary in pieces:
		assert_float(float(pc["off"])).override_failure_message("a gap before the piece at %.0f (the beam covered %.0f)" % [float(pc["off"]), at]).is_equal_approx(at, 0.5)
		at += 20.0 if pc["id"] == &"arcanum_ray_20" else (10.0 if pc["id"] == &"arcanum_ray_10" else 40.0)
	assert_float(at).is_greater_equal(float(beam["length"]) - 5.0)
	for c: Node in _hero.get_parent().get_node("Effects").get_children():
		if c is Node2D and String(c.name).begins_with("arcanum_ray"):
			assert_vector((c as Node2D).scale).is_equal(Vector2.ONE)
			assert_float((c as Node2D).rotation).is_equal_approx(0.0, 0.0001)


# ------------------------------------------------------------------ 3: soft landing, no dust
func test_a_soft_landing_makes_no_dust_and_a_hard_one_does() -> void:
	_arena(Vector2(0, FLOOR_Y - 520.0))
	for i: int in 240:
		await _wait(1)
		if _hero.is_on_floor():
			break
	await _wait(3)
	assert_int(int(AccessoryFx.spawned.get(&"land_hard", 0)) + int(AccessoryFx.spawned.get(&"dust_land", 0))).override_failure_message("a 520 px fall made no hard dust").is_equal(1)  # Run 38: the ringless dust_land everywhere
	AccessoryFx.spawned.clear()
	Input.action_press(&"jump")  # a plain jump back to the same floor
	await _wait(4)
	Input.action_release(&"jump")
	for i: int in 120:
		await _wait(1)
		if _hero.is_on_floor() and i > 10:
			break
	await _wait(3)
	assert_int(int(AccessoryFx.spawned.get(&"land_soft", 0)) + int(AccessoryFx.spawned.get(&"land_hard", 0)) + int(AccessoryFx.spawned.get(&"dust_land", 0))).override_failure_message("a soft landing puffed: %s" % AccessoryFx.spawned).is_equal(0)


# ------------------------------------------------------------------ 4: the glide aura and its mana
func _glide_hero() -> Hero:
	_arena(Vector2(0, FLOOR_Y - 900.0))
	Loadout.set_value("accessory:0", &"seraph_wings")  # Seraph Wings: the glide (and the double jump)
	return _hero


func _glide_ticks(max_ticks: int) -> int:
	Input.action_press(&"jump")
	var n: int = 0
	for i: int in max_ticks:
		await _wait(1)
		if _hero.is_gliding():
			n += 1
	return n


func test_gliding_shows_a_gold_aura_behind_him_and_it_goes_when_the_glide_does() -> void:
	_glide_hero()
	await _wait(2)
	_hero.flight_left = 0.0  # Run 09 B2: with the Seraph Wings a held Jump flies first (1 s); this case is about the glide that follows
	var glided: int = await _glide_ticks(70)
	assert_int(glided).override_failure_message("he never glided").is_greater(10)
	var fx: AccessoryFx = _hero.get_node("AccessoryFx") as AccessoryFx
	assert_object(fx.aura).override_failure_message("no aura node").is_not_null()
	assert_str(String(fx._aura_sheet)).override_failure_message("the Seraph Wings are worn: the streaks are ivory and gold").is_equal("acc_glide_wind_seraph")
	assert_bool(_hero.is_gliding()).is_true()
	assert_bool(fx.aura.visible).override_failure_message("no aura while he glides").is_true()
	assert_int(fx.aura.z_index).override_failure_message("the aura must sit behind his body").is_less(0)
	assert_vector(fx.aura.scale).is_equal(Vector2.ONE)
	assert_float(fx.aura.rotation).is_equal_approx(0.0, 0.0001)
	assert_bool(fx.aura.is_playing()).override_failure_message("the aura loops").is_true()
	Input.action_release(&"jump")
	await _wait(3)
	assert_bool(fx.aura.visible).override_failure_message("the aura stays after the glide ends").is_false()
	# the row turns it off
	F2Tunables.set_value(&"r7b_glide_aura", false)
	_hero.global_position = Vector2(0, FLOOR_Y - 900.0)
	_hero.velocity = Vector2.ZERO
	await _wait(2)
	await _glide_ticks(70)
	assert_bool(fx.aura.visible).override_failure_message("GLIDE AURA OFF still shows it").is_false()


func test_the_glide_costs_mana_and_an_empty_pool_ends_it() -> void:
	_glide_hero()
	_hero.wings_fly()  # registers F2 AIR > WINGS FLY
	F2Tunables.set_value(&"r9b_wing_flight", false)  # Run 09 B2: the Seraph Wings' glide is free by default; the mana rule is the plain glide's (and WINGS FLY OFF)
	await _wait(2)
	F2Tunables.set_value(&"r7b_glide_mana", 12.0)  # 0.2 per tick: easy to read
	_hero.combat.mana = _hero.combat.mana_max
	await _glide_ticks(40)  # the double jump, the fall, then the glide
	_hero.global_position = Vector2(0, FLOOR_Y - 900.0)
	_hero.velocity = Vector2(0, 300.0)
	await _wait(1)
	var m0: float = _hero.combat.mana
	var n: int = await _glide_ticks(20)
	assert_int(n).override_failure_message("no glide to measure").is_greater(10)
	var spent: float = m0 - _hero.combat.mana
	assert_float(spent).override_failure_message("%d glide ticks cost %.2f mana (12 / s = 0.2 each)" % [n, spent]).is_equal_approx(0.2 * float(n), 0.6)
	# an empty pool: the glide ends and he falls at normal speed, holding jump all the time
	_hero.combat.mana = 0.0
	await _wait(1)
	var fell: bool = false
	for i: int in 40:
		await _wait(1)
		if _hero.velocity.y > F2Tunables.get_f(&"glide_fall_px_s", 60.0) + 40.0:
			fell = true
	assert_bool(fell).override_failure_message("with 0 mana he still floated at %.0f px/s" % _hero.velocity.y).is_true()
	assert_bool(_hero.is_gliding()).is_false()
	var fx: AccessoryFx = _hero.get_node("AccessoryFx") as AccessoryFx
	assert_bool(fx.aura.visible).override_failure_message("the aura stays with no mana").is_false()


func test_a_free_glide_costs_nothing() -> void:
	_glide_hero()
	await _wait(2)
	F2Tunables.set_value(&"r7b_glide_mana", 0.0)
	_hero.combat.mana = 50.0
	await _glide_ticks(60)
	assert_bool(_hero.combat.mana >= 50.0).override_failure_message("a free glide cost mana: %.2f" % _hero.combat.mana).is_true()


func test_the_seraph_wings_fold_in_while_he_glides() -> void:
	_glide_hero()
	await _wait(2)
	await _glide_ticks(80)
	var fx: AccessoryFx = _hero.get_node("AccessoryFx") as AccessoryFx
	assert_bool(_hero.is_gliding()).is_true()
	if _hero.visual is HeroPLVisual and F2Tunables.get_b(&"r9b_doll_wings", true):
		# Run 09 B2: the wings are a paper-doll layer on his back (the old pixelfx pair stays hidden); while he glides they hold the glide pose
		assert_bool(fx.wings == null or not fx.wings.visible).is_true()
		var w: Dictionary = {}
		for l: Variant in _hero.visual.gear_debug()["layers"] as Array:
			if String((l as Dictionary)["id"]) == "seraph_wings":
				w = l as Dictionary
		assert_dict(w).is_not_empty()
		assert_bool(bool(w["visible"])).is_true()
		assert_str(String(w["pose"])).is_equal("glide")
		return
	assert_object(fx.wings).is_not_null()
	assert_bool(fx.wings.visible).is_true()
	assert_int(fx.wings.frame).override_failure_message("the wings are on frame %d while he glides: they should hold the folded drawing (%d)" % [fx.wings.frame, AccessoryFx.WINGS_GLIDE_FRAME]).is_equal(AccessoryFx.WINGS_GLIDE_FRAME)


func test_the_glide_streaks_are_wind_white_without_the_wings_and_stop_with_the_glide() -> void:
	_arena(Vector2(0, FLOOR_Y - 900.0))
	F2Tunables.set_value(SkillTree.ALL_ID, true)
	_hero.relics.set_on(&"wings", true)  # the Ichor wings relic glides too, with no accessory worn
	_hero.relics.set_on(&"sigh", true)
	await _wait(2)
	await _glide_ticks(80)
	var fx: AccessoryFx = _hero.get_node("AccessoryFx") as AccessoryFx
	assert_bool(_hero.is_gliding()).override_failure_message("no glide with the relic").is_true()
	assert_str(String(fx._aura_sheet)).is_equal("acc_glide_wind")
	assert_bool(fx.aura.visible).is_true()
	assert_bool(fx.aura.is_playing()).override_failure_message("the streaks are replayed while he glides").is_true()
	Input.action_release(&"jump")
	await _wait(2)
	assert_bool(fx.aura.visible).override_failure_message("the streaks go the tick the glide ends").is_false()

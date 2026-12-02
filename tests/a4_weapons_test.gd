extends GdUnitTestSuite
## Night 02 A4: the four weapons are back (Ferrum sword, Arcanum magic, Sagitta bow, Umbra daggers). Real combat lab, injected input and a pointer
## override. Each weapon's tap, hold and right-click special fire the right AttackData, cost the right mana, and look the way the brief says
## (the Arcanum bolt is pixelfx laser-bolt in violet, the arrow and the plasma shot are 16-angle sheets, the beam is ray segments).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of FAIR_ROW, HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: these check hold-to-charge (Run 10); r11_abilities_test checks AUTO-FIRE AT FULL CHARGE
	F2Tunables.set_value(&"r11a_beam_sweep", false)  # Run 11 A4: the Run 10 one-hit beams; r11_abilities_test checks BEAMS SWEEP
	F2Tunables.set_value(&"a3_beam_full", false)  # Run 03 A3: this suite is about the 200 px beam of Night 02 (the full-length beam has its own tests: r3_a3_test)
	F2Tunables.set_value(&"a3_beam_exact", false)
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroCombat.showcase_only = false
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(weapon: StringName, hero_x: float = 200.0, facing: int = 1, regen: bool = false) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", weapon)
	if not regen:
		F2Tunables.set_value(&"mana_regen", 0.0)
	_aim(Vector2(120.0, 0.0))
	await _wait(8)


## The pointer: `offset` px from the hero's chest (the sampler reads it every tick).
func _aim(offset: Vector2) -> void:
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + offset


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _tap(action: StringName, frames: int = 1) -> void:
	Input.action_press(action)
	await _wait(frames)
	Input.action_release(action)


func _atk() -> String:
	return String(_hero.combat.runner.data.id) if _hero.combat.runner.running else ""


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _attack(id: String) -> AttackData:
	return load("res://data/attacks/%s.tres" % id) as AttackData


# ------------------------------------------------------------------ the data
func test_every_new_move_passes_the_validator_and_names_real_drawings_and_effects() -> void:
	var rv: HeroRigVisual = null
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	rv = _hero.visual as HeroRigVisual
	await _wait(2)
	var ids: Array[String] = [
		"arcanum_beam_charge", "arcanum_beam_charge_air", "arcanum_beam", "arcanum_beam_small", "arcanum_beam_air", "arcanum_beam_small_air",
		"sagitta_charge", "sagitta_charge_air", "sagitta_plasma", "sagitta_plasma_small", "sagitta_plasma_air", "sagitta_plasma_small_air",
		"umbra_flurry_l", "umbra_flurry_r", "umbra_flurry_3", "umbra_air_l", "umbra_air_r", "umbra_air_3", "umbra_blink",
		"sagitta_draw", "sagitta_quick", "sagitta_heavy", "arcanum_bolt_l", "arcanum_bolt_r", "sagitta_parry", "umbra_parry",
	]
	for id: String in ids:
		var d: AttackData = _attack(id)
		assert_object(d).override_failure_message("%s.tres is missing" % id).is_not_null()
		assert_array(AttackValidator.validate(d)).override_failure_message("%s: %s" % [id, str(AttackValidator.validate(d))]).is_empty()
		if d.sprite_anim != &"" and d.input_kind != &"parry":
			assert_bool(rv.has_anim(d.sprite_anim)).override_failure_message("%s names the drawing '%s' that the rig sheet does not have" % [id, d.sprite_anim]).is_true()
		for fx: StringName in [d.fx_id, d.projectile_id, d.impact_fx_id]:
			if fx != &"":
				assert_bool(FxSpawner.has_fx(fx)).override_failure_message("%s names the effect '%s' that is not in the catalog" % [id, fx]).is_true()


func test_the_arcanum_bolt_is_the_pixelfx_laser_bolt_in_violet_at_16_angles_and_the_arrow_and_plasma_have_16_too() -> void:
	for id: String in ["arcanum_bolt_l", "arcanum_bolt_r", "arcanum_air_l", "arcanum_air_r", "arcanum_down", "arcanum_fizzle"]:
		assert_str(String(_attack(id).projectile_id)).is_equal("arcanum_laser")
	var laser: Dictionary = FxSpawner.fx_entry(&"arcanum_laser")
	assert_str(String(laser["pixelfx_id"])).is_equal("calamity/arcane-laser")  # a fork of projectiles/laser-bolt (core, bands, pulses, shimmering tail)
	assert_str(String(laser["palette_ramp"])).is_equal("arcanum")
	for id: StringName in [&"arcanum_laser", &"sagitta_arrow", &"sagitta_arrow_heavy", &"sagitta_plasma", &"arcanum_ray"]:
		var e: Dictionary = FxSpawner.fx_entry(id)
		# Run 11 A1 (exact aim): re-baked at the 17 angles of the 32-step circle (level included), so a sprite is at most 5.6 deg off its flight
		assert_int((e["angles"] as Array).size()).override_failure_message("%s has %d angles" % [id, (e["angles"] as Array).size()]).is_equal(17)
		assert_bool((e["angles"] as Array).has(0.0) or (e["angles"] as Array).has(0)).override_failure_message("%s has no level row" % id).is_true()
	assert_str(String(FxSpawner.fx_entry(&"sagitta_plasma")["pixelfx_id"])).is_equal("calamity/plasma-bolt")  # projectiles/plasma-shot
	assert_str(String(FxSpawner.fx_entry(&"sagitta_arrow")["pixelfx_id"])).is_equal("calamity/sagitta-arrow")


func test_the_four_weapons_are_all_reachable_and_each_special_is_its_own_move() -> void:
	await _setup(&"ferrum")
	assert_array(HeroCombat.shown_types()).is_equal([&"ferrum", &"arcanum", &"sagitta", &"umbra"])
	var want: Dictionary = {&"ferrum": "ferrum_dash_slash", &"arcanum": "arcanum_beam_charge", &"sagitta": "sagitta_charge", &"umbra": "umbra_blink"}
	for w: StringName in want:
		assert_str(String(SkillTree.special_def(w)["attack"])).is_equal(want[w])
	await _tap(&"weapon_3", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("sagitta")
	await _tap(&"weapon_4", 2)
	assert_str(String(_hero.combat.weapon)).is_equal("umbra")


# ------------------------------------------------------------------ the magic
func test_the_bolt_does_3_damage_and_a_tap_is_free() -> void:
	await _setup(&"arcanum")
	_straw("StrawA").position.x = 360.0
	await _wait(2)
	await _tap(&"attack_a")
	await _wait(70)
	assert_bool(_atk().begins_with("arcanum_bolt") or _hero.combat.shots == 1).is_true()
	assert_int(_hero.combat.shots).is_equal(1)
	assert_int(_straw("StrawA").total_damage_taken).is_equal(3)
	assert_float(_hero.combat.mana_spent).is_equal(0.0)


func test_the_charged_beam_fires_on_release_costs_25_and_hits_everything_on_the_line_once() -> void:
	await _setup(&"arcanum")
	var a: StrawDummy = _straw("StrawA")
	var b: StrawDummy = _straw("StrawB")
	a.global_position = Vector2(_hero.global_position.x + 40.0, FLOOR_Y)
	b.global_position = Vector2(_hero.global_position.x + 80.0, FLOOR_Y)
	_aim(Vector2(120.0, -4.0))
	await _wait(4)
	var mana0: float = _hero.combat.mana
	Input.action_press(&"attack_b")
	await _wait(3)
	assert_str(_atk()).is_equal("arcanum_beam_charge")
	assert_float(mana0 - _hero.combat.mana).is_equal_approx(25.0, 0.01)
	await _wait(40)  # held past the full charge: the runner waits on the last charge frame
	assert_str(_atk()).is_equal("arcanum_beam_charge")
	assert_int(_hero.combat.shots).is_equal(0)
	Input.action_release(&"attack_b")
	await _wait(6)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("arcanum_beam")
	assert_float(float(_hero.combat.shot_log[0]["beam"])).is_equal_approx(200.0, 0.5)  # the full beam is 200 px (or to the wall)
	await _wait(6)
	assert_int(a.total_damage_taken).is_equal(8)
	assert_int(b.total_damage_taken).is_equal(8)
	assert_int(a.hit_count).is_equal(1)  # once, though the sweep crosses two ticks


func test_a_short_charge_fires_the_small_beam() -> void:
	await _setup(&"arcanum")
	await _tap(&"attack_b", 12)  # released before the full charge
	await _wait(10)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("arcanum_beam_small")
	assert_float(float(_hero.combat.shot_log[0]["beam"])).is_between(120.0, 140.0)  # two thirds of 200


# ------------------------------------------------------------------ the bow
func test_a_bow_tap_fires_one_quick_arrow_at_the_pointer_and_is_free() -> void:
	await _setup(&"sagitta")
	_aim(Vector2(100.0, -60.0))
	await _wait(3)
	await _tap(&"attack_a")
	await _wait(30)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_quick")
	assert_float(_hero.combat.mana_spent).is_equal(0.0)
	var arrows: Array[Projectile] = Projectile.active_of(&"hero")
	assert_int(arrows.size()).is_equal(1)
	assert_str(String(arrows[0].data.projectile_id)).is_equal("sagitta_arrow_p29")  # Run 09: the arrow trail is fx pick 29
	assert_float(arrows[0].vel.y).is_less(-3.0)  # it flies up toward the pointer (60 px up for 100 forward = 31 degrees)
	assert_float(rad_to_deg(atan2(-arrows[0].vel.y, arrows[0].vel.x))).is_between(25.0, 37.0)


func test_holding_the_bow_repeats_arrows_and_the_repeats_cost_mana_after_the_free_ones() -> void:
	await _setup(&"sagitta")
	Input.action_press(&"attack_a")
	await _wait(150)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.shots).is_greater(4)
	assert_float(_hero.combat.mana_spent).is_greater(0.0)
	# swings 1-3 are free, every repeat after that costs repeat_cost (4)
	assert_float(_hero.combat.mana_spent).is_equal(float(_hero.combat.shots - 3) * 4.0)


func test_the_charged_special_is_a_pierce_plasma_shot_that_costs_25() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)  # Run 10 C1: a full charge is the laser now (tests/r10c_beam_test.gd); OFF = the Run 09 plasma shot
	await _setup(&"sagitta")
	var a: StrawDummy = _straw("StrawA")
	var b: StrawDummy = _straw("StrawB")
	a.global_position = Vector2(_hero.global_position.x + 90.0, FLOOR_Y)
	b.global_position = Vector2(_hero.global_position.x + 150.0, FLOOR_Y)
	_aim(Vector2(120.0, 0.0))
	await _wait(4)
	var mana0: float = _hero.combat.mana
	Input.action_press(&"attack_b")
	await _wait(3)
	assert_str(_atk()).is_equal("sagitta_charge")
	assert_float(mana0 - _hero.combat.mana).is_equal_approx(25.0, 0.01)
	await _wait(40)
	assert_int(_hero.combat.shots).is_equal(0)  # waiting on the full charge
	Input.action_release(&"attack_b")
	await _wait(8)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_plasma")
	var shot: AttackData = _attack("sagitta_plasma")
	assert_int(shot.projectile_pierce).is_greater(0)
	assert_str(String(shot.projectile_id)).is_equal("sagitta_plasma")
	await _wait(40)
	assert_int(a.total_damage_taken).is_equal(7)
	assert_int(b.total_damage_taken).is_equal(7)  # it went through the first one


# ------------------------------------------------------------------ the daggers
func test_a_dagger_tap_is_a_three_hit_string_and_a_hold_repeats_it() -> void:
	await _setup(&"umbra")
	_straw("StrawA").global_position = Vector2(_hero.global_position.x + 22.0, FLOOR_Y)
	await _wait(2)
	Input.action_press(&"attack_a")
	var seen: Array[String] = []
	for f: int in 150:
		await _wait(1)
		var id: String = _atk()
		if id != "" and (seen.is_empty() or seen.back() != id):
			seen.append(id)
	Input.action_release(&"attack_a")
	assert_array(seen.slice(0, 5)).is_equal(["umbra_flurry_l", "umbra_flurry_r", "umbra_flurry_3", "umbra_flurry_l", "umbra_flurry_r"])
	assert_int(_straw("StrawA").total_damage_taken).is_greater(5)


func test_the_blink_strike_jumps_toward_the_pointer_caps_the_distance_and_gives_i_frames() -> void:
	await _setup(&"umbra")
	_hero.global_position = Vector2(200.0, FLOOR_Y - 60.0)
	_aim(Vector2(300.0, 0.0))  # far past the cap
	await _wait(3)
	var from: Vector2 = _hero.global_position
	var mana0: float = _hero.combat.mana
	await _tap(&"attack_b")
	assert_str(_atk()).is_equal("umbra_blink")
	await _wait(8)
	assert_int(_hero.combat.blinks).is_equal(1)
	assert_float(mana0 - _hero.combat.mana).is_equal_approx(25.0, 0.01)
	var moved: float = _hero.combat.last_blink["to"].distance_to(from)
	assert_float(moved).override_failure_message("jumped %.1f px" % moved).is_between(90.0, 98.0)  # the 96 px cap
	assert_bool(_hero.invulnerable).is_true()  # i-frames 2-14
	await _wait(14)
	assert_bool(_hero.invulnerable).is_false()


func test_the_blink_strike_stops_short_of_a_wall_and_never_ends_inside_one() -> void:
	await _setup(&"umbra", 120.0)
	var wall: StaticBody2D = StaticBody2D.new()
	wall.collision_layer = Actor.L_WORLD
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(16.0, 120.0)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(200.0, FLOOR_Y - 60.0)  # 80 px away, spans x 192..208
	_lab.add_child(wall)
	await _wait(3)
	_aim(Vector2(300.0, 0.0))
	await _wait(2)
	await _tap(&"attack_b")
	await _wait(8)
	assert_int(_hero.combat.blinks).is_equal(1)
	var to: Vector2 = _hero.combat.last_blink["to"]
	assert_float(to.x + 6.0).override_failure_message("ended at x %.1f, his body reaches %.1f, the wall begins at 192" % [to.x, to.x + 6.0]).is_less_equal(192.5)
	assert_float(to.x).is_greater(120.0)  # but he did move
	assert_float(float(_hero.combat.last_blink["safe"])).is_less(1.0)


func test_the_blink_pointer_closer_than_the_cap_is_where_he_lands() -> void:
	await _setup(&"umbra")
	_hero.global_position = Vector2(200.0, FLOOR_Y - 60.0)
	_aim(Vector2(50.0, 0.0))
	await _wait(3)
	var from: Vector2 = _hero.global_position
	await _tap(&"attack_b")
	await _wait(8)
	assert_float(_hero.combat.last_blink["to"].distance_to(from)).is_between(46.0, 54.0)


# ------------------------------------------------------------------ the weapon put away
func test_the_weapon_in_hand_is_put_away_in_its_own_place() -> void:
	await _setup(&"ferrum")
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	await _wait(4)
	assert_str(String(rv.debug_state()["upper"])).is_equal("idle")  # the sword rides on his back
	for pair: Array in [[&"sagitta", "idle~bow"], [&"umbra", "idle~dag"], [&"arcanum", "idle~none"], [&"ferrum", "idle"]]:
		_hero.combat.set_slot(&"a", pair[0] as StringName)
		await _wait(6)
		assert_str(String(rv.debug_state()["upper"])).override_failure_message("%s: %s" % [pair[0], rv.debug_state()["upper"]]).is_equal(pair[1])


func test_an_attack_with_each_new_weapon_aims_the_upper_body_over_every_leg_state() -> void:
	for pair: Array in [[&"sagitta", "bow_"], [&"umbra", "dag_"], [&"arcanum", "bolt_"]]:
		await _setup(pair[0] as StringName)
		var rv: HeroRigVisual = _hero.visual as HeroRigVisual
		_aim(Vector2(100.0, -40.0))
		await _wait(2)
		Input.action_press(&"attack_a")
		await _wait(2)
		var up: String = String(rv.debug_state()["upper"])
		assert_bool(up.begins_with(pair[1] as String)).override_failure_message("%s: upper drawing is '%s'" % [pair[0], up]).is_true()
		assert_bool(up.ends_with("@%02d" % _hero.input.aim_index(true))).override_failure_message("%s: '%s' is not at the pointer's aim" % [pair[0], up]).is_true()
		Input.action_release(&"attack_a")
		# the legs keep following movement: run while attacking
		Input.action_press(&"move_right")
		Input.action_press(&"attack_a")
		await _wait(30)
		assert_bool(String(rv.debug_state()["anim"]) in ["run", "run_jog", "run_start"]).is_true()
		Input.action_release(&"move_right")
		Input.action_release(&"attack_a")
		# and in the air
		await _wait(30)  # the combo ends
		_hero.position.y -= 70.0
		await _wait(4)
		Input.action_press(&"attack_a")
		await _wait(3)
		assert_bool(String(rv.debug_state()["anim"]) in ["air_swing", "rise", "apex", "fall"] or String(rv.debug_state()["anim"]).begins_with("a_")).override_failure_message("%s in the air: %s, on floor %s" % [pair[0], str(rv.debug_state()), str(_hero.is_on_floor())]).is_true()
		Input.action_release(&"attack_a")
		after_test()
		before_test()


# ------------------------------------------------------------------ the sword's special and the parries
func test_the_sword_special_is_the_dash_strike_pose_and_effect_and_cuts_through_a_dummy() -> void:
	await _setup(&"ferrum", 200.0)
	var d: AttackData = _attack("ferrum_dash_slash")
	assert_str(String(d.sprite_anim)).is_equal("dash_slash")  # the pixelfx dash-strike poses: cock, cut, down, guard (data/anim/hero_ferrum_dash.json)
	assert_str(String(d.fx_id)).is_equal("ferrum_arc_dash")  # melee/sword-slash, fitted; Night 02 A5: the s1 sheet with its pivot 28 px back (fx_offset 8, not 36)
	assert_str(String(d.spark_fx_id)).is_equal("hit_spark")  # (pixelfx crit-hit is 116 px wide, too big for the hero)
	assert_int(d.startup_f + d.active_f + d.recovery_f).is_equal(22)
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	assert_bool(rv.has_anim(&"dash_slash")).is_true()
	assert_int(int((rv.meta["animations"] as Dictionary)["dash_slash"]["count"])).is_equal(4)
	_straw("StrawA").global_position = Vector2(_hero.global_position.x + 90.0, FLOOR_Y)
	await _wait(3)
	var x0: float = _hero.global_position.x
	var mana0: float = _hero.combat.mana
	await _tap(&"attack_b")
	assert_str(_atk()).is_equal("ferrum_dash_slash")
	assert_float(mana0 - _hero.combat.mana).is_equal_approx(25.0, 0.01)
	var drawn: Array[String] = []
	for f: int in 40:
		await _wait(1)
		var u: String = String(rv.debug_state()["upper"])
		if _atk() != "" and (drawn.is_empty() or drawn.back() != u):
			drawn.append(u)
	assert_array(drawn).override_failure_message("drawings %s" % str(drawn)).contains(["dash_slash"])
	assert_float(_hero.global_position.x - x0).is_greater(60.0)  # the dash carried him
	assert_int(_straw("StrawA").total_damage_taken).is_greater(0)


func test_the_bow_and_the_daggers_each_have_their_own_parry_drawings() -> void:
	for pair: Array in [[&"sagitta", "parry_sagitta"], [&"umbra", "parry_umbra"], [&"ferrum", "parry_ferrum"], [&"arcanum", "parry_arcanum"]]:
		await _setup(pair[0] as StringName)
		var rv: HeroRigVisual = _hero.visual as HeroRigVisual
		assert_bool(rv.has_anim(StringName(pair[1] as String))).is_true()
		assert_int(int((rv.meta["animations"] as Dictionary)[pair[1]]["count"])).is_equal(7)
		await _tap(&"parry")
		await _wait(3)
		assert_str(String(rv.debug_state()["upper"])).override_failure_message("%s: %s" % [pair[0], rv.debug_state()["upper"]]).is_equal(pair[1])
		# a perfect parry: the catch drawing, the counter window, no damage
		var info: HitInfo = HitInfo.new()
		info.damage = 2
		info.kind = &"gold"
		info.parryable = true
		info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
		info.contact = _hero.global_position + Vector2(14.0, -26.0)
		var hp0: int = _hero.hp
		_hero.combat.hurtbox.receive(info)
		await _wait(2)
		assert_int(_hero.hp).is_equal(hp0)
		assert_int(_hero.combat.perfect_parries).is_equal(1)
		assert_bool(_hero.combat.riposte_open()).is_true()
		after_test()
		before_test()


func test_the_weapon_line_is_shown_once_by_the_hero_hud_and_has_no_debug_counters() -> void:
	await _setup(&"umbra")
	await _wait(2)
	# Night 02 A5: the lab's own label no longer repeats the HUD's "UMBRA  RMB BLINK STRIKE 25" line: it is empty unless a riposte is open
	var label: Label = _lab.get("hud") as Label
	if label != null:
		assert_str(label.text).is_empty()
		assert_bool(label.text.contains("UMBRA") or label.text.contains("RMB") or label.text.contains("tier") or label.text.contains("parries")).is_false()


# ------------------------------------------------------------------ the drawings cover every frame of their moves
func test_every_move_with_rig_drawings_has_a_drawing_for_each_of_its_frames() -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	await _wait(2)
	var rv: HeroRigVisual = _hero.visual as HeroRigVisual
	var short: Array[String] = []
	for f: String in DirAccess.get_files_at("res://data/attacks/"):
		if f.get_extension() != "tres":
			continue
		var d: AttackData = load("res://data/attacks/" + f) as AttackData
		if d == null or d.sprite_anim == &"" or d.is_parry() or d.is_parry_catch() or not rv.has_anim(d.sprite_anim):
			continue
		var spec: Dictionary = (rv.meta["animations"] as Dictionary).get(String(d.sprite_anim), {})
		var ticks: int = (spec.get("tick_to_frame", []) as Array).size()
		if ticks < d.total_f():  # a frame past the table would show drawing 0 (a pop to the wind-up)
			short.append("%s: %d drawing ticks for %d frames" % [d.id, ticks, d.total_f()])
	assert_array(short).override_failure_message("short tick tables: %s" % str(short)).is_empty()


func test_a_dagger_hold_repeats_cost_mana_after_the_three_free_swings() -> void:
	await _setup(&"umbra")
	_straw("StrawA").global_position = Vector2(_hero.global_position.x + 22.0, FLOOR_Y)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(120)
	Input.action_release(&"attack_a")
	assert_int(_hero.combat.hold_swings).is_greater(4)
	assert_float(_hero.combat.mana_spent).is_equal(float(_hero.combat.hold_swings - 3) * 4.0)


func test_the_charge_time_row_moves_the_full_charge_frame() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)  # Run 10 C1: a full charge is the laser now (tests/r10c_beam_test.gd); OFF = the Run 09 plasma shot
	F2Tunables.set_value(&"charge_f", 40.0)
	await _setup(&"sagitta")
	Input.action_press(&"attack_b")
	await _wait(30)
	assert_str(_atk()).is_equal("sagitta_charge")
	assert_int(_hero.combat.runner.held_f).is_equal(0)  # still charging at 30 f: the full charge is at 40
	await _wait(25)
	assert_int(_hero.combat.runner.held_f).is_greater(0)  # now waiting on it
	Input.action_release(&"attack_b")
	await _wait(8)
	assert_str(String(_hero.combat.shot_log[0]["id"])).is_equal("sagitta_plasma")  # a full charge fires the big shot


# ------------------------------------------------------------------ one-shot sounds (main's QA request: no "resources still in use at exit")
func test_one_shot_sounds_come_from_a_small_pool_that_lets_go_of_its_streams() -> void:
	await _setup(&"ferrum")
	var snd: StringName = &"sfx_swing_light_01"
	assert_str(MoveRunner.sfx_path(snd)).is_not_equal("")
	for i: int in 24:
		MoveRunner.play_sfx(get_tree(), snd)
	var players: Array[AudioStreamPlayer] = []
	for c: Node in FxSpawner.fx_root(get_tree()).get_children():
		if c is AudioStreamPlayer:
			players.append(c as AudioStreamPlayer)
	assert_int(players.size()).override_failure_message("%d players for 24 sounds" % players.size()).is_between(1, MoveRunner.SFX_POOL_MAX)
	# a player that leaves the tree lets go of its stream (nothing keeps a sample alive at exit)
	for p: AudioStreamPlayer in players:
		p.get_parent().remove_child(p)
		assert_object(p.stream).is_null()
		p.free()


func test_the_beam_only_hits_what_is_on_its_line_and_a_wall_shortens_it() -> void:
	await _setup(&"arcanum")
	var a: StrawDummy = _straw("StrawA")
	var b: StrawDummy = _straw("StrawB")
	a.global_position = Vector2(_hero.global_position.x + 60.0, FLOOR_Y)  # level with the hero: far below a beam aimed 54 degrees up
	b.global_position = Vector2(_hero.global_position.x + 150.0, FLOOR_Y)
	_aim(Vector2(100.0, -140.0))  # up and to the right
	await _wait(4)
	await _tap(&"attack_b", 30)
	await _wait(10)
	assert_int(_hero.combat.shots).is_equal(1)
	assert_int(a.total_damage_taken).override_failure_message("a dummy 60 px ahead on the floor was hit by a beam aimed up").is_equal(0)
	assert_int(b.total_damage_taken).is_equal(0)
	# a wall in the way: the beam stops at it
	await _wait(30)
	var wall: StaticBody2D = StaticBody2D.new()
	wall.collision_layer = Actor.L_WORLD
	var shape: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(16.0, 120.0)
	shape.shape = rect
	wall.add_child(shape)
	wall.position = Vector2(_hero.global_position.x + 100.0, FLOOR_Y - 60.0)
	_lab.add_child(wall)
	await _wait(3)
	_aim(Vector2(120.0, -4.0))
	await _wait(3)
	await _tap(&"attack_b", 30)
	await _wait(8)
	var shot: Dictionary = _hero.combat.shot_log[_hero.combat.shot_log.size() - 1]
	assert_float(float(shot["beam"])).override_failure_message("the beam was %.1f px with a wall 92 px ahead" % float(shot["beam"])).is_less(100.0)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
	F2Tunables.set_value(R35Combat.HIT_ROW, true)


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_sfx"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false

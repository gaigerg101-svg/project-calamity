extends GdUnitTestSuite
## Run 10 C3 (GG: "a lot more skill tree upgrades, and they need to flow and feel very easy to use"). Contract 2: data/skill_nodes.json,
## SkillNodes (state / buy / equip / has_mod), the wheel cycling the owned specials, and ONE case per mod node proving it changes behaviour
## in the real combat lab (each mod forced on, then compared with the same action without it where that is the clearest proof).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero
var _changed: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F (the final gate): this old suite pins GG's old side of F2 FEEL > R28 CRUNCH (the crunch is tests/r28_f_crunch_test.gd)
	F2Tunables.set_value(&"r28_empty_hands", false)  # and of R28 EMPTY HANDS (no mana or before the awakening: the empty-handed kit, tests/r28_f_unarmed_test.gd)
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: these check hold-to-charge (Run 10); r11_abilities_test checks AUTO-FIRE AT FULL CHARGE
	F2Tunables.set_value(&"r11a_beam_sweep", false)  # Run 11 A4: the Run 10 one-hit beams; r11_abilities_test checks BEAMS SWEEP
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	SkillNodes.reset_for_test()
	Loadout.test_mode = false
	Loadout.ichor = 0
	_changed.clear()
	Events.special_changed.connect(_on_special)
	StatusEffects.log.clear()


func after_test() -> void:
	F2Tunables.set_value(&"r28_crunch", true)  # Run 28 F: back to the defaults for the suites after this one
	F2Tunables.set_value(&"r28_empty_hands", true)
	Events.special_changed.disconnect(_on_special)
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	SkillNodes.reset_for_test()
	for w: String in ["ferrum", "arcanum", "sagitta"]:
		Loadout._rmb[w] = ""
	HeroHud.enabled = true
	F2Tunables.end_test()


func _on_special(w: StringName, s: StringName) -> void:
	_changed.append("%s:%s" % [w, s])


func _setup(weapon: StringName, special: String = "") -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(200.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	Loadout._rmb[String(weapon)] = special
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _press(a: StringName, ticks: int = 1) -> void:
	Input.action_press(a)
	await _wait(ticks)
	Input.action_release(a)


func _straw(n: String) -> StrawDummy:
	return _lab.get_node(n) as StrawDummy


func _place(n: String, dx: float) -> StrawDummy:
	var s: StrawDummy = _straw(n)
	s.global_position = Vector2(_hero.global_position.x + dx, FLOOR_Y)
	return s


func _mod(m: StringName, on: bool = true) -> void:
	SkillNodes.forced_mods[m] = on


# ------------------------------------------------------------------ data and the API
func test_every_page_has_at_least_five_behaviour_mods_and_the_rows_follow_the_contract() -> void:
	var per: Dictionary = {}
	for n: Dictionary in SkillNodes.all():
		assert_int(String(n["name"]).length()).override_failure_message(String(n["id"])).is_less_equal(14)
		assert_int(String(n["desc"]).length()).override_failure_message(String(n["id"])).is_less_equal(40)
		assert_str(String(n["name"])).is_equal(String(n["name"]).to_upper())
		for r: Variant in (n["requires"] as Array):
			assert_bool(SkillNodes.node(StringName(String(r))).is_empty()).override_failure_message("%s needs unknown %s" % [n["id"], r]).is_false()
		if n["kind"] == &"mod":
			per[n["page"]] = int(per.get(n["page"], 0)) + 1
	for page: StringName in [&"sword", &"magic", &"bow", &"move"]:
		assert_int(int(per.get(page, 0))).override_failure_message("page %s" % page).is_greater_equal(5)
	print("r10c nodes: %s (+ specials)" % str(per))


func test_buying_is_one_click_it_pays_owns_and_a_special_is_equipped_at_once() -> void:
	assert_str(String(SkillNodes.state(&"sword_dash_slash"))).is_equal("equipped")  # the base special: owned and in the slot
	assert_str(String(SkillNodes.state(&"sword_spin"))).is_equal("locked")  # 0 Ichor
	assert_str(SkillNodes.why_locked(&"sword_spin")).is_equal("NEEDS 1 ICHOR")
	Loadout.ichor = 5
	assert_str(String(SkillNodes.state(&"sword_spin"))).is_equal("can_buy")
	assert_str(String(SkillNodes.state(&"sword_spin_pull"))).is_equal("locked")  # needs SPIN SLASH first
	assert_str(SkillNodes.why_locked(&"sword_spin_pull")).is_equal("NEEDS SPIN SLASH")
	assert_str(String(SkillNodes.click(&"sword_spin"))).is_equal("bought")
	assert_int(Loadout.ichor).is_equal(4)
	assert_str(String(SkillNodes.state(&"sword_spin"))).is_equal("equipped")
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("spin_slash")
	assert_bool(_changed.has("ferrum:spin_slash")).is_true()
	assert_str(String(SkillNodes.state(&"sword_dash_slash"))).is_equal("owned")
	assert_str(String(SkillNodes.click(&"sword_dash_slash"))).is_equal("equipped")  # one click back
	assert_str(String(Loadout.rmb_of(&"ferrum"))).is_equal("")
	assert_str(String(SkillNodes.click(&"sword_spin_pull"))).is_equal("bought")
	assert_bool(SkillNodes.has_mod(&"spin_pull")).is_true()
	assert_int(Loadout.ichor).is_equal(2)
	Loadout.test_mode = true
	assert_str(String(SkillNodes.click(&"sword_reaper"))).is_equal("bought")  # test mode: free
	assert_int(Loadout.ichor).is_equal(2)


func test_the_wheel_cycles_the_owned_specials_and_off_it_switches_weapons() -> void:
	await _setup(&"ferrum")
	Loadout.test_mode = true
	SkillNodes.buy(&"sword_spin")
	SkillNodes.buy(&"sword_reaper")
	SkillNodes.equip(&"sword_dash_slash")
	_changed.clear()
	assert_array(_hero.combat.owned_specials(&"ferrum")).contains_exactly([&"", &"spin_slash", &"reaper"])
	_hero.combat._wheel = 1
	await _wait(2)
	assert_str(String(_hero.combat.current_special(&"ferrum"))).is_equal("spin_slash")
	_hero.combat._wheel = 1
	await _wait(2)
	assert_str(String(_hero.combat.current_special(&"ferrum"))).is_equal("reaper")
	_hero.combat._wheel = 1
	await _wait(2)
	assert_str(String(_hero.combat.current_special(&"ferrum"))).is_equal("")  # wraps
	assert_array(_changed).contains_exactly(["ferrum:spin_slash", "ferrum:reaper", "ferrum:"])
	assert_str(String(_hero.combat.weapon)).is_equal("ferrum")
	F2Tunables.set_value(&"r10_wheel_specials", false)
	_hero.combat._wheel = 1
	await _wait(2)
	assert_str(String(_hero.combat.weapon)).is_not_equal("ferrum")  # the Run 09 wheel


# ------------------------------------------------------------------ sword
func test_spin_pull_draws_the_body_in() -> void:
	await _setup(&"ferrum", "spin_slash")
	var s: StrawDummy = _place("StrawA", 50.0)
	await _wait(4)
	var x0: float = s.global_position.x
	_mod(&"spin_pull")
	Input.action_press(&"attack_b")
	var nearest: float = INF
	for t: int in 30:
		await _wait(1)
		if t == 1:
			Input.action_release(&"attack_b")
		nearest = minf(nearest, absf(s.global_position.x - _hero.global_position.x))
	print("r10c spin pull: dummy %.0f px from him, pulled to %.0f px" % [x0 - _hero.global_position.x, nearest])
	assert_int(s.hit_count).is_greater(0)
	assert_float(nearest).is_less(absf(x0 - _hero.global_position.x) - 8.0)


func test_soul_reap_heals_on_a_reaper_hit() -> void:
	await _setup(&"ferrum", "reaper")
	_place("StrawA", 40.0)
	_hero.hp = 2
	_mod(&"reap_heal")
	await _wait(2)
	await _press(&"attack_b", 2)
	await _wait(40)
	assert_int(_hero.hp).is_equal(3)


func test_second_wind_a_dash_slash_hit_gives_the_dash_back() -> void:
	await _setup(&"ferrum")
	_place("StrawA", 50.0)
	_mod(&"dash_slash_reset")
	await _wait(2)
	await _press(&"attack_b", 2)
	await _wait(30)
	assert_bool(_hero.combat.mods.log.has("second wind")).is_true()
	assert_int(_hero._dash_ready_tick).is_less_equal(_hero.tick)


func test_blood_edge_the_third_hit_bleeds() -> void:
	await _setup(&"ferrum")
	var s: StrawDummy = _place("StrawA", 30.0)
	_mod(&"third_bleed")
	await _wait(2)
	for i: int in 3:
		await _press(&"attack_a", 2)
		await _wait(22)
	var bled: bool = false
	for e: Dictionary in StatusEffects.log:
		if e["kind"] == &"bleeding" and e["victim"] == s:
			bled = true
	assert_bool(bled).override_failure_message("no bleed after 3 hits (%d hits)" % s.hit_count).is_true()


func test_shockwave_a_full_cleave_rolls_a_wave_along_the_floor() -> void:
	await _setup(&"ferrum", "charged_cleave")
	var far: StrawDummy = _place("StrawB", 140.0)  # past the chop's own reach
	await _wait(2)
	_mod(&"cleave_wave")
	var ids: Dictionary = {}
	Input.action_press(&"attack_b")
	for t: int in 100:
		await _wait(1)
		if t == 50:
			Input.action_release(&"attack_b")
		if _hero.combat.runner.running:
			ids["%s@%d" % [_hero.combat.runner.data.id, _hero.combat.runner.data.startup_f]] = true
	print("r10c shockwave moves: %s" % str(ids.keys()))
	print("r10c shockwave: bursts %d, far dummy hits %d" % [_hero.combat.mods.bursts, far.hit_count])
	assert_int(_hero.combat.mods.bursts).is_equal(SkillMods.WAVE_STEPS)
	assert_int(far.hit_count).is_equal(1)  # once per wave


# ------------------------------------------------------------------ magic
func test_storm_beam_shocks() -> void:
	await _setup(&"arcanum")
	var s: StrawDummy = _place("StrawA", 80.0)
	_mod(&"beam_shock")
	await _wait(2)
	await _press(&"attack_b", 40)
	await _wait(10)
	var shocked: bool = false
	for e: Dictionary in StatusEffects.log:
		shocked = shocked or (e["kind"] == &"shocked" and e["victim"] == s)
	assert_bool(shocked).is_true()


func test_twin_pillar_rises_twice() -> void:
	await _setup(&"arcanum", "rune_pillar")
	var s: StrawDummy = _place("StrawA", 118.0 if _hero.wears_pl_body() else 12.0)  # under the pointer (the full-body twin) or on him (the rig body's alternate)
	_mod(&"pillar_twice")
	await _wait(2)
	await _press(&"attack_b", 2)
	await _wait(60)
	print("r10c twin pillar: bursts %d, dummy hits %d" % [_hero.combat.mods.bursts, s.hit_count])
	assert_int(_hero.combat.mods.bursts).is_equal(1)
	assert_int(s.hit_count).is_greater_equal(2)


func test_star_seeker_drops_the_stars_at_the_pointer() -> void:
	await _setup(&"arcanum", "starfall")
	var s: StrawDummy = _place("StrawA", 150.0)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(150.0, -20.0)
	await _wait(3)
	await _press(&"attack_b", 2)
	await _wait(50)
	var without: int = s.hit_count
	_mod(&"star_seek")
	_hero.combat.gain_mana(100.0)
	await _press(&"attack_b", 2)
	await _wait(50)
	print("r10c star seeker: dummy 150 px away hit %d without, %d with; seek x %.0f" % [without, s.hit_count - without, SpecialAim.last_seek_x])
	assert_int(without).is_equal(0)
	assert_int(s.hit_count - without).is_greater(0)


func test_void_burst_bursts_when_the_orb_ends() -> void:
	await _setup(&"arcanum", "void_orb")
	_mod(&"void_burst")
	await _wait(2)
	await _press(&"attack_b", 2)
	await _wait(50)
	assert_int(_hero.combat.mods.bursts).is_equal(1)


func test_piercing_bolt_goes_through_the_first_body() -> void:
	await _setup(&"arcanum")
	var a: StrawDummy = _place("StrawA", 60.0)
	var b: StrawDummy = _place("StrawB", 110.0)
	_mod(&"bolt_pierce")
	_hero.input.mouse_override = _hero.global_position + Vector2(200.0, -22.0)
	await _wait(3)
	await _press(&"attack_a", 2)
	await _wait(40)
	print("r10c piercing bolt: hits %d / %d" % [a.hit_count, b.hit_count])
	assert_int(a.hit_count + b.hit_count).is_greater_equal(2)


# ------------------------------------------------------------------ bow
func test_searing_laser_burns_again() -> void:
	await _setup(&"sagitta")
	var s: StrawDummy = _place("StrawA", 90.0)
	_mod(&"laser_linger")
	await _wait(2)
	await _press(&"attack_b", 40)
	await _wait(60)
	print("r10c searing laser: dummy hits %d" % s.hit_count)
	assert_int(s.hit_count).is_greater_equal(3)


func test_hunter_mark_doubles_the_arrow_on_a_lasered_foe() -> void:
	await _setup(&"sagitta")
	var s: StrawDummy = _place("StrawA", 90.0)
	_mod(&"laser_mark")
	await _wait(2)
	await _press(&"attack_b", 40)
	await _wait(40)
	var d0: int = s.total_damage_taken
	await _press(&"attack_a", 2)
	await _wait(40)
	var quick: int = (load("res://data/attacks/sagitta_quick.tres") as AttackData).damage
	print("r10c hunter mark: arrow did %d (quick %d)" % [s.total_damage_taken - d0, quick])
	assert_bool(_hero.combat.mods.log.has("mark")).is_true()
	assert_int(s.total_damage_taken - d0).is_greater_equal(quick * 2 - 1)


func test_triple_shot_fires_three_arrows() -> void:
	await _setup(&"sagitta")
	_mod(&"triple_shot")
	await _wait(2)
	await _press(&"attack_a", 1)
	await _wait(6)
	assert_int(Projectile.active_of(&"hero").size()).is_equal(3)


func test_ricochet_turns_an_arrow_off_a_wall() -> void:
	await _setup(&"sagitta")
	for n: String in ["StrawA", "StrawB", "StrawC"]:
		if _lab.has_node(n):
			_place(n, -260.0)
	MoveKit.box(_lab, Rect2(_hero.global_position.x + 70.0, FLOOR_Y - 300.0, 30.0, 300.0))
	_mod(&"ricochet")
	await _wait(3)
	await _press(&"attack_a", 1)
	var bounced: int = 0
	for t: int in 30:
		await _wait(1)
		for p: Projectile in Projectile.active_of(&"hero"):
			bounced = maxi(bounced, p.bounces)
			if t % 3 == 0:
				print("r10c ricochet t%d: arrow at %s vel %s bounces_left %d" % [t, str(p.global_position), str(p.vel), p.bounces_left])
	assert_int(bounced).is_equal(1)


func test_split_plasma_splits_on_its_first_hit() -> void:
	await _setup(&"sagitta")
	_place("StrawA", 80.0)
	_mod(&"plasma_split")
	await _wait(2)
	var n0: int = Projectile.splits_spawned
	await _press(&"attack_b", 14)  # a partial charge: the plasma arrow
	await _wait(30)
	assert_int(Projectile.splits_spawned - n0).is_equal(2)


# ------------------------------------------------------------------ move
func test_double_dash_two_dashes_in_a_row() -> void:
	await _setup(&"ferrum")
	_mod(&"double_dash")
	await _press(&"dash", 1)
	await _wait(maxi(_hero.tuning.dash_len_f, 2) + 2)
	assert_int(_hero._dash_ready_tick).is_less_equal(_hero.tick)  # ready at once
	await _press(&"dash", 1)
	await _wait(2)
	assert_str(String(_hero.state)).is_equal("dash")
	await _wait(maxi(_hero.tuning.dash_len_f, 2) + 2)
	assert_int(_hero._dash_ready_tick).is_greater(_hero.tick)  # the third waits for the cooldown


func test_flow_a_hit_makes_the_dash_ready() -> void:
	await _setup(&"ferrum")
	_place("StrawA", 30.0)
	_mod(&"hit_dash_ready")
	_hero._dash_ready_tick = _hero.tick + 999
	await _press(&"attack_a", 2)
	await _wait(12)
	assert_int(_hero._dash_ready_tick).is_less_equal(_hero.tick)


func test_warp_echo_hurts_where_he_vanished() -> void:
	await _setup(&"ferrum")
	var s: StrawDummy = _place("StrawA", 120.0)
	_mod(&"warp_echo")
	await _wait(2)
	Events.warp_out.emit(s.global_position, Vector2.RIGHT)
	await _wait(SkillMods.WARP_ECHO_F + 6)
	assert_int(s.hit_count).is_equal(1)


func test_calm_mind_a_parry_fills_mana() -> void:
	await _setup(&"ferrum")
	_hero.combat.mana = 10.0
	_mod(&"parry_mana")
	Events.parried.emit(_hero, HitInfo.new(), true)
	assert_float(_hero.combat.mana).is_greater_equal(10.0 + SkillMods.PARRY_MANA_PERFECT - 0.01)


func test_through_cut_the_dash_hits_what_it_passes() -> void:
	await _setup(&"ferrum")
	var s: StrawDummy = _place("StrawA", 60.0)
	_mod(&"dash_cut")
	await _wait(2)
	await _press(&"dash", 1)
	await _wait(20)
	assert_int(s.hit_count).is_equal(1)

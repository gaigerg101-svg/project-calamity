extends GdUnitTestSuite
## Run 04B B1 (V3_NEXT_COMBAT_FEEL.md): impact tiers, both-sides hit-stop, stun, Poise, the contact-frame / smear contract and the red box.
##   every attack has a tier and a sound recipe; the numbers of the table; both sides freeze the tier's frames; the finisher stuns the dummy 30 f and a
##   special 42 f; a Poise breaks only on finishers and specials and holds 72 f (x1.3 damage); the hit slot sounds in the contact tick, the swing slot on
##   the frame before the first active frame, a whiff plays the swing only; held repeats keep the light freeze; nothing draws a hit rectangle by default.

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"r28_crunch", false)  # Run 28 F: this suite pins Run 27's hits (F2 FEEL > R28 CRUNCH OFF); the crunch is tests/r28_f_crunch_test.gd
	HeroHud.enabled = false
	Impact.log.clear()
	SoundCues.log.clear()
	MoveRunner.sfx_requests.clear()


func after_test() -> void:
	for a: StringName in [&"dash", &"jump", &"move_right", &"move_left", &"move_down", &"attack_a", &"attack_b"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	Bridge.stop()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.disk_in_headless = false
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.end_test()


func _arena(weapon: StringName = &"ferrum") -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", weapon)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _add_dummy(x: float, slide: bool = false) -> StrawDummy:
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	_dummy.knockable = slide
	return _dummy


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _start(id: StringName) -> void:
	_hero.combat._begin(_hero.combat.attacks[id])


## Waits for the dummy's next hit; returns the physics frames waited (-1 = none in `limit`).
func _until_hit(limit: int = 40) -> int:
	var before: int = _dummy.hit_count
	for i: int in limit:
		await get_tree().physics_frame
		if _dummy.hit_count > before:
			return i
	return -1


## Frames in a row (from now) an actor's own tick counter stands still: its hit-stop.
func _frozen_frames(a: Actor, limit: int = 40) -> int:
	var last: int = a.tick
	var n: int = 0
	for i: int in limit:
		await get_tree().physics_frame
		if a.tick == last:
			n += 1
		else:
			break
		last = a.tick
	return n


func _blow(tier: StringName, damage: int = 1, stun: int = 0) -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.damage = damage
	info.tier = tier
	info.stun_f = stun
	info.source_pos = Vector2(-40.0, MoveKit.FLOOR_Y)
	info.team = &"hero"
	return info


# ------------------------------------------------------------------ the data
func test_every_attack_has_a_tier_and_a_sound_recipe() -> void:
	var dir: DirAccess = DirAccess.open("res://data/attacks")
	var n: int = 0
	var counts: Dictionary = {}
	for f: String in dir.get_files():
		if not f.ends_with(".tres"):
			continue
		var d: AttackData = load("res://data/attacks/" + f) as AttackData
		assert_object(d).is_not_null()
		n += 1
		assert_bool(d.impact_tier in Impact.TIERS).override_failure_message("%s: tier '%s'" % [f, d.impact_tier]).is_true()
		counts[d.impact_tier] = int(counts.get(d.impact_tier, 0)) + 1
		if d.is_parry() or d.is_parry_catch():
			assert_str(String(d.impact_tier)).override_failure_message("%s should be parry tier" % f).is_equal("parry")
		else:
			assert_bool(SoundCues.has_event(d.hit_recipe)).override_failure_message("%s: recipe '%s' is not a SoundCues event" % [f, d.hit_recipe]).is_true()
	print("B1 TIERS %d attacks: %s" % [n, counts])
	assert_int(n).is_greater(40)
	for v: StringName in Impact.SPECIAL_RECIPE.values():
		assert_bool(SoundCues.has_event(v)).is_true()
	var tiers: Dictionary = {
		&"ferrum_slash_1": &"light", &"ferrum_slash_2": &"medium", &"ferrum_slash_3": &"finisher", &"ferrum_dash_slash": &"medium",
		&"umbra_flurry_l": &"light", &"umbra_flurry_3": &"finisher", &"umbra_blink": &"special", &"arcanum_bolt_l": &"light",
		&"arcanum_burst": &"special", &"arcanum_beam": &"special", &"sagitta_quick": &"light", &"sagitta_plasma": &"special",
	}
	for id: StringName in tiers:
		var d2: AttackData = load("res://data/attacks/%s.tres" % id) as AttackData
		assert_str(String(d2.impact_tier)).override_failure_message(String(id)).is_equal(String(tiers[id]))


func test_the_tier_table_numbers() -> void:
	assert_int(Impact.hitstop(&"light", &"ferrum")).is_equal(3)
	assert_int(Impact.hitstop(&"light", &"sagitta")).is_equal(3)
	assert_int(Impact.hitstop(&"light", &"umbra")).is_equal(2)
	assert_int(Impact.hitstop(&"light", &"arcanum")).is_equal(2)
	assert_int(Impact.hitstop(&"medium", &"ferrum")).is_equal(4)
	assert_int(Impact.hitstop(&"finisher", &"ferrum")).is_equal(10)
	assert_int(Impact.hitstop(&"finisher", &"umbra")).is_equal(8)
	assert_int(Impact.hitstop(&"special", &"ferrum")).is_equal(12)
	assert_int(Impact.hitstop(&"parry", &"ferrum")).is_equal(4)
	assert_int(Impact.stun_frames(&"light")).is_equal(0)
	assert_int(Impact.stun_frames(&"medium")).is_equal(0)
	assert_int(Impact.stun_frames(&"finisher")).is_equal(30)
	assert_int(Impact.stun_frames(&"special")).is_equal(42)
	assert_array([Impact.shake(&"light", 3), Impact.shake(&"medium", 4), Impact.shake(&"finisher", 10), Impact.shake(&"special", 12)]).is_equal(
		[Vector2i(0, 0), Vector2i(1, 4), Vector2i(2, 8), Vector2i(3, 10)])
	assert_int(Impact.shake(&"parry", 4).x).is_equal(2)


func test_held_swings_after_the_third_keep_the_light_freeze() -> void:
	assert_int(Impact.hitstop(&"finisher", &"ferrum", 3)).is_equal(10)  # the third swing of a string is still a full finisher
	assert_int(Impact.hitstop(&"finisher", &"ferrum", 4)).is_equal(3)
	assert_int(Impact.hitstop(&"medium", &"ferrum", 5)).is_equal(3)
	assert_int(Impact.hitstop(&"finisher", &"umbra", 6)).is_equal(2)
	assert_int(Impact.hitstop(&"special", &"ferrum", 9)).is_equal(12)  # a special is never a held swing
	F2Tunables.set_value(&"imp_held_after", 0.0)
	assert_int(Impact.hitstop(&"finisher", &"ferrum", 9)).is_equal(10)  # 0 = the rule is off


func test_a_special_promotes_a_plain_move() -> void:
	var d: AttackData = load("res://data/attacks/ferrum_dash_slash.tres") as AttackData
	var plain: HitInfo = _blow(&"")
	Impact.prepare(plain, d, null, 3.0)
	assert_str(String(plain.tier)).is_equal("medium")
	var promoted: HitInfo = _blow(&"")
	Impact.prepare(promoted, d, null, 3.0, Impact.SPECIAL)
	assert_str(String(promoted.tier)).is_equal("special")
	assert_int(promoted.hitstop_f).is_equal(12)
	assert_int(promoted.stun_f).is_equal(42)
	assert_str(String(Impact.recipe_of(promoted, d))).is_equal("ferrum_dash_slash_hit")
	assert_str(String(Impact.recipe_of(plain, d))).is_equal("ferrum_hit_2")


func test_impact_tiers_off_gives_the_old_freeze_and_no_stun() -> void:
	F2Tunables.set_value(&"imp_new", false)
	var d: AttackData = load("res://data/attacks/ferrum_slash_3.tres") as AttackData
	var info: HitInfo = _blow(&"")
	info.damage = 4
	Impact.prepare(info, d, null, 4.0)
	assert_int(info.stun_f).is_equal(0)
	assert_int(info.hitstop_f).is_equal(HitFeel.hitstop(4, &"ferrum"))
	assert_float(Poise.amount_of(_blow(&"finisher"))).is_equal(0.0)  # no tiers, no poise


# ------------------------------------------------------------------ Poise
func test_poise_breaks_only_on_finishers_and_specials_and_holds_90_frames() -> void:  # Run 11 lane C: 72 -> 90 (1.5 s punish window)
	var p: Poise = Poise.new().setup(&"sapheart")
	assert_float(p.max_value).is_equal(4.0)
	assert_float(Poise.max_for(&"desire")).is_equal(5.0)
	assert_float(Poise.max_for(&"worm")).is_equal(4.0)
	assert_int(p.stagger_frames).is_equal(90)
	var broke: Array[int] = []
	p.broken.connect(func(f: int) -> void: broke.append(f))
	for tier: StringName in [&"light", &"medium", &"parry", &"", &"light", &"medium", &"light", &"medium", &"light"]:
		p.hit(_blow(tier))
	assert_float(p.value).override_failure_message("normal hits filled the poise").is_equal(0.0)
	assert_bool(p.is_broken()).is_false()
	for i: int in 3:
		assert_bool(p.hit(_blow(&"finisher"))).is_false()
	assert_bool(p.hit(_blow(&"special"))).is_true()  # 3 finishers + 1 special = 4
	assert_bool(p.is_broken()).is_true()
	assert_array(broke).is_equal([90])
	assert_int(p.scaled(10)).is_equal(13)  # x1.3 while broken
	assert_bool(p.hit(_blow(&"finisher"))).override_failure_message("it fills while broken").is_false()
	var ticks: int = 0
	while p.is_broken() and ticks < 200:
		p.tick()
		ticks += 1
	assert_int(ticks).is_equal(90)
	assert_int(p.scaled(10)).is_equal(10)
	assert_float(p.value).is_equal(0.0)  # it starts empty again
	assert_int(p.breaks).is_equal(1)


func test_the_poise_damage_bonus_carries_its_fraction() -> void:
	var p: Poise = Poise.new().setup(&"dummy")
	p.add(99.0)
	var total: int = 0
	for i: int in 10:
		total += p.scaled(1)
	assert_int(total).override_failure_message("ten one-point blows while broken dealt %d" % total).is_between(12, 13)


# ------------------------------------------------------------------ both sides freeze, stun (the scene)
func test_a_finisher_freezes_both_sides_ten_frames_and_stuns_the_dummy_thirty() -> void:
	_arena()
	_add_dummy(30.0)
	F2Tunables.set_value(&"hit_knock", 0.0)
	await _wait(10)
	_start(&"ferrum_slash_3")
	var w: int = await _until_hit()
	assert_int(w).override_failure_message("slash 3 never hit the dummy").is_greater_equal(0)
	assert_int(_dummy.last_freeze).is_equal(10)
	assert_str(String(_dummy.last_tier)).is_equal("finisher")
	assert_int(_dummy.stun_f).override_failure_message("stun on the hit frame").is_equal(30)
	assert_bool(_hero.hitstop_f > 0 and _dummy.hitstop_f > 0).override_failure_message("both sides must be frozen on the contact tick").is_true()
	var hero_frozen: int = await _frozen_frames(_hero)
	var dummy_frozen: int = await _frozen_frames(_dummy)
	print("B1 FINISHER freeze hero %d (after 1 frame), dummy %d" % [hero_frozen, dummy_frozen])
	# the hero and the dummy froze together: measured from the same start, both stand still for the rest of the 10 frames
	assert_int(hero_frozen + 1).is_between(8, 11)
	assert_int(_dummy.stun_f).is_greater(25)
	var ticks: int = 0
	while _dummy.stun_f > 0 and ticks < 90:
		await get_tree().physics_frame
		if not (_dummy.hitstop_f > 0):
			ticks += 1
	assert_int(_dummy.stun_f).is_equal(0)
	assert_int(_dummy.stuns).is_equal(1)
	var blows: Array[Dictionary] = Impact.log.filter(func(r: Dictionary) -> bool: return r["id"] == &"ferrum_slash_3")  # Run 05: the thorns' own blows log fin_thorns
	assert_int(blows.size()).is_greater(0)
	assert_int(int(blows.back()["freeze"])).is_equal(10)


func test_the_dummy_stun_is_30_own_ticks_after_a_finisher_and_42_after_a_special() -> void:
	_arena()
	_add_dummy(30.0)
	await _wait(5)
	var finisher: HitInfo = _blow(&"finisher", 4, 30)
	finisher.hitstop_f = 10
	_dummy.hurtbox.receive(finisher)
	assert_int(_dummy.stun_f).is_equal(30)
	var n: int = 0
	while _dummy.stun_f > 0 and n < 200:
		await get_tree().physics_frame
		if _dummy.hitstop_f == 0:
			n += 1
	# the freeze (10 f) does not count down the stun: 30 of the dummy's own ticks
	var own: int = _dummy.tick
	assert_int(_dummy.stun_f).is_equal(0)
	assert_int(n).override_failure_message("stun lasted %d free frames" % n).is_between(29, 31)
	var special: HitInfo = _blow(&"special", 4, 42)
	special.hitstop_f = 12
	_dummy.hurtbox.receive(special)
	assert_int(_dummy.stun_f).is_equal(42)
	assert_int(_dummy.last_freeze).is_equal(12)
	assert_int(own).is_greater(0)


func test_a_special_hit_on_the_dummy_freezes_12_stuns_42_and_dips_the_music() -> void:
	_arena(&"arcanum")
	_add_dummy(30.0)
	F2Tunables.set_value(&"hit_knock", 0.0)
	await _wait(10)
	_start(&"arcanum_burst")
	var w: int = await _until_hit(30)
	assert_int(w).override_failure_message("the sigil burst never hit the dummy").is_greater_equal(0)
	assert_int(_dummy.last_freeze).is_equal(12)
	assert_int(_dummy.stun_f).is_equal(42)
	var row: Dictionary = Impact.log.back()
	assert_str(String(row["tier"])).is_equal("special")
	assert_int(int(row["duck"])).is_equal(40)
	assert_int(int(row["shake"])).is_equal(3)
	var music: Node = get_tree().root.get_node("Music")
	assert_float(float((music.call("state") as Dictionary)["hit_left"])).is_greater(0.0)
	assert_bool(SoundCues.log.has(&"arcanum_sigil_burst") or SoundCues.log.has(&"hit_arcanum_burst")).override_failure_message("the burst sounds (Run 05 B4: its event table plays hit_arcanum_burst on contact)").is_true()


func test_the_hero_keeps_moving_when_hero_freezes_too_is_off() -> void:
	F2Tunables.set_value(&"imp_hero_freeze", false)
	_arena()
	_add_dummy(30.0)
	await _wait(10)
	_start(&"ferrum_slash_3")
	var w: int = await _until_hit()
	assert_int(w).is_greater_equal(0)
	assert_int(_hero.hitstop_f).override_failure_message("Day 01's rule: only the target freezes on the ground").is_equal(0)
	assert_int(_dummy.hitstop_f).is_greater(0)


func test_a_poise_breaks_the_dummy_after_four_finishers_and_normal_hits_never_stun() -> void:
	_arena()
	_add_dummy(30.0)
	await _wait(3)
	for i: int in 12:
		_dummy.hurtbox.receive(_blow(&"light" if i % 2 == 0 else &"medium", 1, 0))
	assert_int(_dummy.stuns).is_equal(0)
	assert_float(_dummy.poise.value).is_equal(0.0)
	assert_bool(_dummy.staggered()).is_false()
	for i: int in 4:
		_dummy.hurtbox.receive(_blow(&"finisher", 1, 30))
	assert_bool(_dummy.staggered()).override_failure_message("4 finishers must break the poise").is_true()
	var hp: int = _dummy.health.hp
	_dummy.hurtbox.receive(_blow(&"light", 10, 0))
	assert_int(hp - _dummy.health.hp).override_failure_message("x1.3 while staggered").is_equal(13)
	var n: int = 0
	while _dummy.staggered() and n < 300:
		await get_tree().physics_frame
		if _dummy.hitstop_f == 0:
			n += 1
	print("B1 POISE dummy staggered for %d free frames" % n)
	assert_int(n).is_between(88, 92)  # Run 11 lane C: the stagger is 90 frames (1.5 s punish window), it was 72
	assert_bool(_dummy.staggered()).is_false()


# ------------------------------------------------------------------ the contact frame and the smear frame
func test_the_hit_slot_sounds_in_the_contact_tick_and_a_whiff_plays_the_swing_only() -> void:
	# Run 05 B4: the sword's sounds come from its event table (whoosh_<id> on the smear frame, hit_<id> when the blow connects), not from sfx / hit_recipe
	_arena()
	await _wait(8)
	var data: AttackData = _hero.combat.attacks[&"ferrum_slash_1"]
	assert_int(data.sfx_frame()).is_equal(data.first_active_f() - 1)
	# a whiff first: no dummy
	SoundCues.log.clear()
	_start(&"ferrum_slash_1")
	var swing_frame: int = -1
	for i: int in 30:
		if swing_frame < 0 and SoundCues.log.has(&"whoosh_ferrum_slash_1"):
			swing_frame = _hero.combat.runner.frame
		await get_tree().physics_frame
	assert_int(swing_frame).override_failure_message("the swing sound frame %d, the smear frame is %d" % [swing_frame, data.first_active_f() - 1]).is_equal(data.first_active_f() - 1)
	assert_bool(SoundCues.log.has(&"hit_ferrum_slash_1")).override_failure_message("a whiff must not play a hit sound").is_false()
	# now the same swing on a dummy: the freeze, the stun-less hit and the sound in ONE tick
	await _wait(30)
	_add_dummy(30.0)
	await _wait(2)
	SoundCues.log.clear()
	_start(&"ferrum_slash_1")
	var hit_frame: int = -1
	var sound_frame: int = -1
	var freeze_frame: int = -1
	for i: int in 30:
		await get_tree().physics_frame
		if sound_frame < 0 and SoundCues.log.has(&"hit_ferrum_slash_1"):
			sound_frame = i
		if hit_frame < 0 and _dummy.hit_count > 0:
			hit_frame = i
		if freeze_frame < 0 and _dummy.hitstop_f > 0:
			freeze_frame = i
	print("B1 CONTACT tick: hit %d, hit sound %d, freeze %d" % [hit_frame, sound_frame, freeze_frame])
	assert_int(hit_frame).is_greater_equal(0)
	assert_int(sound_frame).is_equal(hit_frame)
	assert_int(freeze_frame).is_equal(hit_frame)


func test_a_held_string_keeps_the_full_finisher_once_then_the_light_freeze() -> void:
	_arena()
	_add_dummy(30.0)
	F2Tunables.set_value(&"hit_knock", 0.0)
	await _wait(10)
	Input.action_press(&"attack_a")
	for i: int in 330:
		await get_tree().physics_frame
		if Impact.log.filter(func(r: Dictionary) -> bool: return r["tier"] == &"finisher" and r["id"] == &"ferrum_slash_3").size() >= 2:
			break
	Input.action_release(&"attack_a")
	var fin: Array[int] = []
	for r: Dictionary in Impact.log:
		if r["tier"] == &"finisher" and r["id"] == &"ferrum_slash_3":  # Run 05: the thorns' own blows (id fin_thorns) have a short freeze of their own
			fin.append(int(r["freeze"]))
	print("B1 HELD finisher freezes in a held string: %s" % [fin])
	assert_int(fin.size()).override_failure_message("fewer than two finishers in the held string").is_greater_equal(2)
	assert_int(fin[0]).is_equal(10)
	assert_int(fin[1]).is_equal(3)


# ------------------------------------------------------------------ the red box
func test_nothing_draws_a_hit_rectangle_with_the_default_settings() -> void:
	assert_bool(F2Tunables.get_b(&"show_reach", false)).is_false()
	_arena()
	_add_dummy(30.0)
	await _wait(5)
	Input.action_press(&"attack_a")
	await _wait(60)
	Input.action_release(&"attack_a")
	var world: Node = _hero.get_parent()
	assert_int(world.find_children("*", "ReachOverlay", true, false).size()).override_failure_message("a ReachOverlay exists in normal play").is_equal(0)
	assert_int(world.find_children("*", "HitboxOverlay", true, false).size()).is_equal(0)
	assert_bool(PlaytestMenu.NO_SAVE.has(&"show_hitboxes")).is_true()


func test_show_reach_is_a_debug_row_in_cheats_that_is_never_saved() -> void:
	var path: String = "user://r4b_b1_f2.cfg"
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value("f2", "show_reach", true)  # what a stray capture once left in the saved file
	cf.set_value("f2", "hit_shake", 2.0)
	cf.save(path)
	F2Tunables.end_test()
	F2Tunables.disk_in_headless = true
	F2Tunables.save_path = path
	F2Tunables.persist = true
	HitFeel.register_reach_f2()
	assert_bool(F2Tunables.get_b(&"show_reach", true)).override_failure_message("a saved ON came back").is_false()
	assert_str(F2Tunables.section_of(HitFeel.DEBUG_TAB)).is_equal("CHEATS")
	assert_bool(F2Tunables.row(&"show_reach").is_empty()).is_false()
	assert_bool(F2Tunables.row(&"show_reach")["default"]).is_false()
	assert_bool((F2Tunables.rows(HitFeel.REACH_TAB) as Array).any(func(r: Dictionary) -> bool: return r["id"] == &"show_reach")).override_failure_message("SHOW REACH is still on the REACH page").is_false()
	F2Tunables.set_value(&"show_reach", true)
	F2Tunables.set_value(&"reach_ferrum_x", 1.5)  # a normal row is written, so the file was really saved
	var after: ConfigFile = ConfigFile.new()
	assert_int(after.load(path)).is_equal(OK)
	assert_bool(after.has_section_key("f2", "show_reach")).override_failure_message("show_reach was written to the saved file").is_false()
	assert_bool(after.has_section_key("f2", "reach_ferrum_x")).is_true()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

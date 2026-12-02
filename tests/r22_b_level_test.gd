extends GdUnitTestSuite
## Run 22 lane B (GG F4): the level bar. The thresholds of data/levels.json, what earns (and what never does), the stat each level gives
## (health, mana, damage %), the save and the load, the F2 OFF = Run 21, and the moment (a beam behind him in opal colours, a one-line card,
## a chime, a stop of at most 30 ticks). Nothing here touches GG's user://loadout.cfg: persistence is pointed at a temp file.

const TMP: String = "user://tests/r22_b_level.cfg"

var _hero: Hero


func before_test() -> void:
	Loadout.xp_in_headless = true  # the bar is inert in a headless run unless a test opts in (one shared process)
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	Loadout.save_path = Loadout.SAVE_PATH
	Inventory.reset_to_defaults()
	HeroHud.enabled = false
	HeroCombat.showcase_only = true
	LevelUpMoment.log_lines.clear()
	LevelUpMoment.plays = 0
	Loadout.moment.clear_card()
	SoundCues.log.clear()


func after_test() -> void:
	Loadout.xp_in_headless = false
	get_tree().paused = false
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	Loadout.persist = false
	Loadout.save_path = Loadout.SAVE_PATH
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	Loadout.reset_to_defaults()
	Inventory.reset_to_defaults()
	F2Tunables.end_test()


func test_the_thresholds() -> void:
	assert_int(Levels.max_level()).is_equal(10)
	assert_int(Levels.level_for_xp(0)).is_equal(1)
	assert_int(Levels.level_for_xp(7)).is_equal(1)
	assert_int(Levels.level_for_xp(8)).is_equal(2)
	assert_int(Levels.level_for_xp(19)).is_equal(2)
	assert_int(Levels.level_for_xp(20)).is_equal(3)
	assert_int(Levels.level_for_xp(239)).is_equal(9)
	assert_int(Levels.level_for_xp(240)).is_equal(10)
	assert_int(Levels.level_for_xp(99999)).override_failure_message("the top level holds").is_equal(10)
	assert_float(Levels.progress(0)).is_equal(0.0)
	assert_float(Levels.progress(14)).override_failure_message("14 of 8..20 is half").is_equal_approx(0.5, 0.001)
	assert_float(Levels.progress(240)).is_equal(1.0)
	var last: int = -1
	for r: Dictionary in Levels.rows():  # the file itself: thresholds climb, every level has one stat and a card that fits one line
		assert_int(int(r["xp"])).override_failure_message("level %s does not climb" % r["level"]).is_greater(last)
		last = int(r["xp"])
		assert_bool(["max_hp", "max_mana", "damage_pct"].has(str(r["stat"]))).is_true()
		var card: String = Levels.card(int(r["level"]))
		assert_bool(card.length() > 8 and card.length() <= 26).override_failure_message("card '%s'" % card).is_true()
	assert_str(Levels.card(2)).is_equal("LEVEL 2: +1 HEALTH")
	assert_str(Levels.card(3)).is_equal("LEVEL 3: +10 MANA")
	assert_str(Levels.card(4)).is_equal("LEVEL 4: +4% DAMAGE")


func test_only_earned_ichor_fills_the_bar() -> void:
	Loadout.ichor = 20
	Inventory.add_ichor(-5)  # a spend in the Grimoire
	Inventory.add_ichor(30)  # a refund / the SHOWCASE purse top-up
	assert_int(Loadout.xp).override_failure_message("a spend or a top-up never counts").is_equal(0)
	Inventory.earn_ichor(3)
	assert_int(Loadout.xp).is_equal(3)
	assert_int(Loadout.ichor).override_failure_message("earning also fills the purse").is_equal(20 - 5 + 30 + 3)
	assert_int(Loadout.level()).is_equal(1)
	assert_float(Loadout.level_progress()).is_equal_approx(3.0 / 8.0, 0.001)
	assert_int(Loadout.xp_in_level()).is_equal(3)
	assert_int(Loadout.xp_for_next()).is_equal(8)
	Inventory.earn_ichor(5)
	assert_int(Loadout.level()).is_equal(2)
	Inventory.add_ichor(-8)
	assert_int(Loadout.xp).override_failure_message("spending never lowers the bar").is_equal(8)
	assert_int(Loadout.level()).is_equal(2)


func test_every_level_gained_fires_once_and_the_card_is_one_line() -> void:
	var got: Array[String] = []
	var cb: Callable = func(lv: int, card: String) -> void: got.append("%d|%s" % [lv, card])
	Loadout.leveled_up.connect(cb)
	Loadout.add_xp(7)
	assert_array(got).is_empty()
	Loadout.add_xp(1)  # 8: level 2
	assert_array(got).is_equal(["2|LEVEL 2: +1 HEALTH"])
	got.clear()
	Loadout.add_xp(42)  # 50: levels 3 and 4 in one go
	assert_array(got).is_equal(["3|LEVEL 3: +10 MANA", "4|LEVEL 4: +4% DAMAGE"])
	Loadout.leveled_up.disconnect(cb)


func test_each_level_gives_its_stat() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var hp0: int = _hero.max_hp
	var mana0: float = _hero.combat.mana_max
	assert_float(WeaponTiers.damage_mult(&"ferrum")).is_equal_approx(1.0, 0.0001)
	Loadout.add_xp(8)  # level 2: +1 health, and a gain heals by the gain
	assert_int(_hero.max_hp).is_equal(hp0 + 1)
	assert_int(_hero.hp).is_equal(_hero.max_hp)
	Loadout.add_xp(12)  # level 3: +10 mana
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_float(_hero.combat.mana_max).is_equal_approx(mana0 + 10.0, 0.01)
	Loadout.add_xp(16)  # level 4: +4% damage
	assert_float(Loadout.level_damage_mult()).is_equal_approx(1.04, 0.0001)
	assert_float(WeaponTiers.damage_mult(&"ferrum")).override_failure_message("the live tier factor carries the level's damage").is_equal_approx(1.04, 0.0001)
	assert_float(WeaponTiers.damage_mult(&"ferrum", 1)).override_failure_message("a preview of a tier does not").is_equal_approx(1.0, 0.0001)
	Loadout.set_level(10)
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(3.0)
	assert_float(Loadout.level_stat(&"max_mana")).is_equal(30.0)
	assert_float(Loadout.level_stat(&"damage_pct")).is_equal(14.0)


func test_saved_and_loaded_with_the_loadout() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	Loadout.persist = true
	Loadout.save_path = TMP
	Loadout.add_xp(50)
	assert_bool(FileAccess.file_exists(TMP)).is_true()
	Loadout.reset_to_defaults()
	assert_int(Loadout.xp).override_failure_message("a fresh start is level 1").is_equal(0)
	assert_bool(Loadout.load_saved()).is_true()
	assert_int(Loadout.xp).is_equal(50)
	assert_int(Loadout.level()).is_equal(4)
	# an old file with no xp key (before Run 22) loads as level 1
	var cf: ConfigFile = ConfigFile.new()
	cf.set_value(Loadout.SECTION, "weapon", "ferrum")
	cf.save(TMP)
	Loadout.reset_to_defaults()
	assert_bool(Loadout.load_saved()).is_true()
	assert_int(Loadout.level()).is_equal(1)


func test_off_is_run_21() -> void:
	F2Tunables.add_toggle("SKILLS", Loadout.F2_LEVELS, "R22 LEVELS", "probe", true)
	F2Tunables.set_value(Loadout.F2_LEVELS, false)
	Loadout.add_xp(500)
	assert_int(Loadout.xp).override_failure_message("nothing accrues while OFF").is_equal(0)
	assert_int(Loadout.level()).is_equal(1)
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(0.0)
	assert_float(Loadout.level_damage_mult()).is_equal(1.0)
	assert_float(Loadout.level_progress()).is_equal(0.0)
	assert_int(LevelUpMoment.plays).is_equal(0)
	F2Tunables.set_value(Loadout.F2_LEVELS, true)
	Loadout.add_xp(8)
	assert_int(Loadout.level()).is_equal(2)


func test_the_moment_beam_burst_card_chime_and_a_short_stop() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	Loadout.add_xp(8)
	assert_int(LevelUpMoment.plays).is_equal(1)
	assert_str(LevelUpMoment.last_card).is_equal("LEVEL 2: +1 HEALTH")
	var beam: AnimatedSprite2D = _hero.get_node_or_null(^"LevelBeam") as AnimatedSprite2D
	assert_object(beam).override_failure_message("a beam on him").is_not_null()
	assert_bool(beam.show_behind_parent and beam.z_index < 0).override_failure_message("drawn BEHIND him").is_true()
	assert_int(beam.sprite_frames.get_frame_count(&"play")).is_equal(24)
	var burst: Node2D = _hero.get_node_or_null(^"LevelBurst") as Node2D
	assert_object(burst).is_not_null()
	assert_bool(burst.show_behind_parent).is_true()
	assert_bool(SoundCues.log.has(&"level_up")).override_failure_message("the chime").is_true()
	assert_bool(SoundCues.id_layers(&"level_up").size() > 0).override_failure_message("level_up has files in data/sfx_map.json").is_true()
	assert_int(LevelUpMoment.last_stop_f).override_failure_message("play never stops for more than 30 ticks").is_less_equal(30)
	var card: Node = Loadout.moment.get_node_or_null(^"LevelCard")
	assert_object(card).is_not_null()
	assert_bool(bool(card.call(&"is_up"))).override_failure_message("the card is up").is_true()
	for i: int in 45:
		await get_tree().physics_frame
	assert_object(_hero.get_node_or_null(^"LevelBurst")).override_failure_message("the burst is gone after 40 ticks").is_null()
	for i: int in 40:
		await get_tree().physics_frame
	assert_object(_hero.get_node_or_null(^"LevelBeam")).override_failure_message("the beam is gone after 24 frames at 20 fps").is_null()


func test_the_moment_switch_off_is_silent_but_the_level_counts() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	F2Tunables.add_toggle("SKILLS", Loadout.F2_MOMENT, "R22 LEVEL-UP MOMENT", "probe", true)
	F2Tunables.set_value(Loadout.F2_MOMENT, false)
	Loadout.add_xp(8)
	assert_int(Loadout.level()).is_equal(2)
	assert_int(LevelUpMoment.plays).is_equal(0)
	assert_object(_hero.get_node_or_null(^"LevelBeam")).is_null()
	assert_bool(SoundCues.log.has(&"level_up")).is_false()


func test_the_burst_and_the_beam_use_only_the_four_opal_hues_and_no_gold() -> void:
	var img: Image = (load(LevelUpMoment.SHEET) as Texture2D).get_image()
	var gold: Array[Color] = [Color8(138, 68, 16), Color8(224, 138, 20), Color8(255, 201, 52), Color8(255, 240, 138)]  # the Ichor ramp; the cream f8f2e0 is the eye's own silver-white
	var seen: Dictionary = {}
	var half: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.01:
				continue
			if c.a < 0.99:
				half += 1
			seen[c.to_html(false)] = true
	assert_int(half).override_failure_message("alpha is 0 or 255 only").is_equal(0)
	for g: Color in gold:
		assert_bool(seen.has(g.to_html(false))).override_failure_message("a gold pixel %s in the level beam" % g.to_html(false)).is_false()
	for h: Variant in EyeTrail.OPAL:  # the burst takes its colours from the eye's cycle: none of them is the Ichor gold
		for c2: Variant in (h as Array):
			for g2: Color in gold:
				assert_bool((c2 as Color).is_equal_approx(g2)).override_failure_message("the burst's palette has a gold %s" % (c2 as Color).to_html(false)).is_false()


func test_the_hud_has_the_level_rail_inside_the_plate_width_and_the_flash_follows_a_level_up() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var hud: HeroHud = HeroHud.attach(_hero)
	await get_tree().physics_frame
	assert_object(hud).is_not_null()
	var part: Control = hud.parts.get(&"LevelBar", null)
	assert_object(part).is_not_null()
	assert_vector(part.position).is_equal(HeroHud.AT_LEVEL)
	assert_bool(HeroHud.AT_LEVEL.x + float(HeroHud.LEVEL_BAR_W) + 3.0 <= HeroHud.AT_PLATE.x + 154.0).override_failure_message("the rail stays inside the plate's width (the plate does not grow)").is_true()
	assert_int(hud.level_flash_f).is_equal(0)
	Loadout.add_xp(8)
	assert_int(hud.level_flash_f).override_failure_message("the rail flashes on a level-up").is_greater(0)


func test_ring_two_is_off_by_default_and_when_on_gives_crit_and_run_speed() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	Loadout.set_level(10)
	assert_bool(Loadout.ring2_on()).override_failure_message("ring 2 is OFF by default (a feel number: GG decides)").is_false()
	assert_float(Loadout.level_stat(&"crit_pct")).is_equal(0.0)
	assert_float(Inventory.stat(&"run_speed_mult", 1.0)).is_equal_approx(1.0, 0.0001)
	assert_bool(Loadout.crit_roll(0.0)).override_failure_message("no crit chance with ring 2 off").is_false()
	F2Tunables.add_toggle("SKILLS", Loadout.F2_RING2, "R22 LEVEL RING 2", "probe", false)
	F2Tunables.set_value(Loadout.F2_RING2, true)
	assert_float(Loadout.level_stat(&"crit_pct")).is_equal(8.0)
	assert_float(Loadout.level_stat(&"move_speed_pct")).is_equal(6.0)
	assert_float(Inventory.stat(&"run_speed_mult", 1.0)).is_equal_approx(1.06, 0.0001)
	assert_float(_hero.combat.accessories.speed_mult()).override_failure_message("the hero reads it").is_equal_approx(1.06, 0.0001)
	assert_bool(Loadout.crit_roll(0.05)).is_true()
	assert_bool(Loadout.crit_roll(0.5)).is_false()
	assert_str(Levels.card(5, true)).is_equal("LEVEL 5: +1 HEALTH +2% CRIT")
	assert_str(Levels.card(5, false)).is_equal("LEVEL 5: +1 HEALTH")
	assert_str(Levels.card(9, true)).is_equal("LEVEL 9: +10 MANA +2% SPEED")


func test_a_ring_two_crit_lands_as_a_crit_and_hits_harder() -> void:
	Loadout.set_level(10)
	F2Tunables.add_toggle("SKILLS", Loadout.F2_RING2, "R22 LEVEL RING 2", "probe", false)
	F2Tunables.set_value(Loadout.F2_RING2, true)
	var lab: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(lab)
	_hero = lab.get_node("Hero") as Hero
	(lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(220.0, 320.0)
	_hero.facing = 1
	for i: int in 8:
		await get_tree().physics_frame
	var seed_k: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	while true:  # a seed whose first roll is a crit (below 8%), so the first landed hit is one
		rng.seed = seed_k
		if rng.randf() < 0.05:
			break
		seed_k += 1
	Loadout._crit_rng.seed = seed_k
	var seen: Array[HitInfo] = []
	_hero.combat.runner.hit_landed.connect(func(info: HitInfo, _hb: Hurtbox, _at: Vector2) -> void: seen.append(info))
	for f: int in 60:
		if f % 8 < 4:
			Input.action_press(&"attack_a")
		else:
			Input.action_release(&"attack_a")
		await get_tree().physics_frame
		if not seen.is_empty():
			break
	Input.action_release(&"attack_a")
	assert_bool(not seen.is_empty()).override_failure_message("the swing landed").is_true()
	assert_bool(seen[0].crit).override_failure_message("the first hit rolled a crit").is_true()
	assert_bool(seen[0].damage >= int(seen[0].data.damage) + 1).override_failure_message("a crit deals more (x%.1f)" % _hero.combat.runner.crit_mult).is_true()
	lab.queue_free()
	_hero = null


func test_the_hit_stop_is_data_zero_by_default_and_never_more_than_30() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	await get_tree().physics_frame
	var d: Dictionary = Levels.data()
	assert_int(int(d.get("stop_ticks", -1))).override_failure_message("no unasked stall by default (GG: nothing stops him)").is_equal(0)
	Loadout.add_xp(8)
	assert_int(_hero.hitstop_f).is_equal(0)
	d["stop_ticks"] = 99  # a number past the cap
	LevelUpMoment.room_key = 0  # Run 27 T: one level moment a room: the second level counts as the next room's
	Loadout.add_xp(12)
	assert_int(LevelUpMoment.last_stop_f).is_equal(30)
	assert_int(_hero.hitstop_f).is_equal(30)
	d["stop_ticks"] = 0


func test_the_card_is_never_up_without_its_words() -> void:
	Loadout.add_xp(8)
	var card: Node = Loadout.moment.get_node_or_null(^"LevelCard")
	assert_object(card).is_not_null()
	var up: int = 0
	for i: int in 170:
		await get_tree().physics_frame
		var life: int = int(card.get("life_f"))
		var txt: String = String(card.get("text"))
		assert_bool(life <= 0 or txt != "").override_failure_message("tick %d: the plate is up (life %d) with no words" % [i, life]).is_true()
		if life > 0:
			up += 1
	var want: int = int(Levels.data().get("card_ticks", 150))
	assert_int(up).override_failure_message("the card shows for card_ticks (%d), not for ever" % want).is_between(want - 8, want + 5)
	assert_int(int(card.get("life_f"))).is_equal(0)


func test_in_a_headless_run_the_bar_is_inert_unless_a_test_opts_in() -> void:
	Loadout.xp_in_headless = false
	assert_bool(Loadout.levels_on()).override_failure_message("a kill in one suite must not give the next one a level").is_false()
	Inventory.earn_ichor(50)
	assert_int(Loadout.xp).is_equal(0)
	assert_int(Loadout.level()).is_equal(1)
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(0.0)
	assert_float(WeaponTiers.damage_mult(&"ferrum")).is_equal_approx(1.0, 0.0001)
	Loadout.xp_in_headless = true
	assert_bool(Loadout.levels_on()).is_true()


func test_the_grimoire_portrait_never_copies_the_level_beam() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var screen: SkillTreeScreen = SkillTreeScreen.attach(_hero)
	await get_tree().physics_frame
	Loadout.add_xp(8)
	var beam: AnimatedSprite2D = _hero.get_node_or_null(^"LevelBeam") as AnimatedSprite2D
	assert_object(beam).is_not_null()
	assert_bool(beam.has_meta(&"portrait_skip")).is_true()
	screen.open()
	var p: GearPanel.Portrait = screen.get("_portrait") as GearPanel.Portrait
	p.refresh()
	var found: Array[Array] = []
	p._collect(_hero, found, 0)
	for row: Array in found:
		assert_bool(row[2] == beam).override_failure_message("the portrait mirrored the level beam (a tall column over him)").is_false()
	screen.close()


func test_cards_queue_and_never_overlap() -> void:
	var card: Node = Loadout.moment.get_node(^"LevelCard")
	card.call(&"say", "LEVEL 4: +4% DAMAGE", 120)
	for i: int in 10:
		await get_tree().physics_frame
	card.call(&"say", "FERRUM TIER 2: TEMPERED", 120)  # a tier-up in the same 2 s
	card.call(&"say", "LEVEL 5: +1 HEALTH", 120)  # and another level
	var seen: Array[String] = []
	var first_b: int = -1
	var shown_before_b: int = 0
	for i: int in 400:
		await get_tree().physics_frame
		var t: String = String(card.get("text"))
		if t != "" and (seen.is_empty() or seen.back() != t):
			seen.append(t)
			if t == "FERRUM TIER 2: TEMPERED":
				first_b = i
				shown_before_b = 10 + i
	assert_array(seen).override_failure_message("in order, one at a time: %s" % [seen]).is_equal(["LEVEL 4: +4% DAMAGE", "FERRUM TIER 2: TEMPERED", "LEVEL 5: +1 HEALTH"])
	assert_bool(first_b >= 0 and shown_before_b >= LevelUpMoment.CARD_MIN_F - 2 and shown_before_b <= LevelUpMoment.CARD_MIN_F + 4).override_failure_message("the first card gave way after ~%d ticks (it was %d)" % [LevelUpMoment.CARD_MIN_F, shown_before_b]).is_true()
	assert_int(int(card.get("life_f"))).override_failure_message("all gone after the last").is_equal(0)


func test_the_story_chain_plays_at_base_stats_and_the_trials_and_labs_carry_the_levels() -> void:
	var old: Node = get_tree().current_scene
	var fake: Node = Node.new()
	fake.name = "FakeStory"
	get_tree().root.add_child(fake)
	fake.scene_file_path = "res://rooms/showcase/landing.tscn"
	get_tree().current_scene = fake
	assert_bool(Loadout.in_story()).is_true()
	assert_bool(Loadout.levels_on()).override_failure_message("no levels in the story (the Desire fight is tuned at base stats)").is_false()
	Loadout.add_xp(500)
	assert_int(Loadout.xp).override_failure_message("no xp earned there either").is_equal(0)
	assert_float(Loadout.level_stat(&"max_hp")).is_equal(0.0)
	fake.scene_file_path = "res://rooms/finale/finale.tscn"
	Loadout._story_scene = null  # one node stands in for three scenes: forget the cached answer (a real scene change is a new node)
	assert_bool(Loadout.in_story()).is_true()
	fake.scene_file_path = "res://rooms/trials/trials_room.tscn"
	Loadout._story_scene = null
	assert_bool(Loadout.in_story()).is_false()
	Loadout.add_xp(20)
	assert_int(Loadout.level()).is_equal(3)
	get_tree().current_scene = old
	Loadout._story_scene = null
	fake.queue_free()


func test_a_new_hero_reads_the_level_stats_after_the_scene_change_and_xp_0_says_nothing() -> void:
	Loadout.set_level(5)  # +2 health on the books
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for i: int in 3:
		await get_tree().physics_frame
	assert_int(_hero.max_hp).override_failure_message("a hero spawned at level 5 has the bonus").is_equal(5 + 2)
	MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	var seen: Array[int] = [0]
	var cb: Callable = func() -> void: seen[0] += 1
	Inventory.gear_changed.connect(cb)
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	for i: int in 3:
		await get_tree().physics_frame
	var at_xp0: int = seen[0]
	Inventory.gear_changed.disconnect(cb)
	assert_int(Loadout._hero_spawned_calls_gear_changed()).override_failure_message("xp 0: no extra gear_changed from the level code").is_equal(0)
	assert_int(at_xp0).is_greater_equal(0)

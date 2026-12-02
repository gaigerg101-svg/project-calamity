extends GdUnitTestSuite
## Run 05 lane B, B3 (V3_RUN_05.md): the base finishers of every weapon (tiers 1-3), ground only (M1). Sword: thorns (session 1). Daggers: the third cut of the
## string fires the vine whip, which pulls what it hits IN. Magic: every third landed hit fires the spore burst at the point of impact. Bow: every third landed
## arrow fires the root snare at the target's feet. One box per thorn while it rises; one tick sound per thorn as it rises. A boss only loses Poise to a
## finisher (impact tier "finisher"), never a full root. The path (lane C) may swap the art through UpgradePaths.finisher / finisher_extras.

const BASE_FX: Array[StringName] = [&"fin_thorns", &"fin_vine_whip", &"fin_spore_burst", &"fin_root_snare", &"fin_earth_spike"]

var _hero: Hero
var _dummy: StrawDummy


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.FINISHERS, true)  # Run 07 B0: the finishers start OFF in the game (GG, 9 Nov); this suite tests the finishers themselves
	HeroHud.enabled = false
	Finisher.log.clear()
	Finisher.sound_log.clear()
	SoundCues.id_log.clear()


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	_dummy = null
	Bridge.stop()
	MoveRunner.stop_all_sfx()
	HeroHud.enabled = true
	HeroCombat.showcase_only = true
	F2Tunables.disk_in_headless = false
	F2Tunables.save_path = F2Tunables.SAVE_PATH
	F2Tunables.end_test()


func _arena(weapon: StringName, y: float = MoveKit.FLOOR_Y) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, y), "crisp")
	HeroCombat.showcase_only = false
	_hero.combat.set_slot(&"a", weapon)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	return _hero


func _add_dummy(x: float) -> StrawDummy:
	_dummy = StrawDummy.new()
	_dummy.position = Vector2(x, MoveKit.FLOOR_Y)
	_hero.get_parent().add_child(_dummy)
	return _dummy


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _fired(fx_id: StringName) -> int:
	var n: int = 0
	for e: Dictionary in Finisher.log:
		if e["id"] == fx_id:
			n += 1
	return n


func _hit(at: Vector2) -> void:
	Events.hit_landed.emit(_hero, _dummy, at, 3)


# ------------------------------------------------------------------ the data
func test_every_base_finisher_has_a_sheet_its_own_boxes_and_a_sound_on_its_hit_frames() -> void:
	for id: StringName in BASE_FX:
		assert_bool(FxSpawner.has_fx(id)).override_failure_message("%s is not in the catalog" % id).is_true()
		assert_bool(ArcRects.has(id)).override_failure_message("%s has no arc_rects data" % id).is_true()
		assert_int(ArcRects.hit_frames(id).size()).override_failure_message("%s has no hit frames" % id).is_greater_equal(1)
		var sid: StringName = Finisher.sound_id_for(id)
		assert_str(String(sid)).override_failure_message("%s plays no sound" % id).is_not_empty()
		for layer_var: Variant in SoundCues.id_layers(sid):
			for fv: Variant in ((layer_var as Dictionary).get("files", []) as Array):
				assert_str(MoveRunner.sfx_path(StringName(String(fv)))).override_failure_message("%s: %s has no stream" % [sid, fv]).is_not_empty()
	assert_int(ArcRects.hit_frames(&"fin_thorns").size()).override_failure_message("a thorn per hit frame").is_greater_equal(5)
	assert_str(String(Finisher.sound_id_for(&"fin_earth_spike_umbra"))).override_failure_message("the colour variants share the spike's sounds").is_equal("fin_earth_spike_hit")
	assert_str(String(Finisher.sound_id_for(&"fin_thorns"))).is_equal("fin_thorns_tick")


func test_the_dagger_string_ends_in_the_vine_whip_and_only_the_ground_cut_carries_it() -> void:
	var g: AttackData = load("res://data/attacks/umbra_flurry_3.tres") as AttackData
	var a: AttackData = load("res://data/attacks/umbra_air_3.tres") as AttackData
	assert_str(String(g.finisher_fx)).is_equal("fin_vine_whip")
	assert_str(String(a.finisher_fx)).override_failure_message("the air cut has no finisher").is_empty()


# ------------------------------------------------------------------ daggers
func test_the_third_cut_on_the_ground_fires_the_vine_whip_and_in_the_air_it_does_not() -> void:
	_arena(&"umbra")
	_add_dummy(50.0)
	_hero.combat._begin(_hero.combat.attacks[&"umbra_flurry_3"])
	await _wait(8)
	assert_int(_fired(&"fin_vine_whip")).override_failure_message("log %s" % str(Finisher.log)).is_equal(1)
	assert_str(String(Finisher.log[0]["weapon"])).is_equal("umbra")
	assert_str(String(Finisher.log[0]["kind"])).is_equal("vine_whip")
	MoveKit.drop(_hero)
	Finisher.log.clear()
	_arena(&"umbra", MoveKit.FLOOR_Y - 120.0)
	await _wait(3)
	assert_bool(_hero.is_on_floor()).is_false()
	_hero.combat._begin(_hero.combat.attacks[&"umbra_flurry_3"])
	await _wait(8)
	assert_int(Finisher.log.size()).override_failure_message("a finisher fired in the air: %s" % str(Finisher.log)).is_equal(0)


func test_the_vine_whip_pulls_what_it_hits_toward_the_hero_and_deals_a_finisher_tier_blow() -> void:
	_arena(&"umbra")
	_add_dummy(60.0)
	_dummy.health.max_hp = 99
	_dummy.health.hp = 99
	var start_x: float = _dummy.position.x
	Finisher.fire(_hero, &"fin_vine_whip", _hero.global_position + Vector2(8.0, 0.0), 1, &"umbra", &"vine_whip")
	var min_x: float = start_x
	var max_x: float = start_x
	for i: int in 90:
		await get_tree().physics_frame
		min_x = minf(min_x, _dummy.position.x)
		max_x = maxf(max_x, _dummy.position.x)
	assert_int(_dummy.hit_count).override_failure_message("the whip never hit a dummy 60 px ahead").is_greater_equal(1)
	assert_str(String(_dummy.last_tier)).override_failure_message("a finisher is tier finisher (a boss loses Poise, never a root)").is_equal("finisher")
	assert_float(min_x).override_failure_message("the dummy was not pulled in (x %.1f -> min %.1f, max %.1f, hero x %.1f, away %d)" % [start_x, min_x, max_x, _hero.global_position.x, _dummy._away]).is_less(start_x - 2.0)
	assert_bool(_hero.global_position.x >= -1.0).override_failure_message("the whip moved the hero back").is_true()


# ------------------------------------------------------------------ magic and bow
func test_every_third_landed_arcanum_hit_fires_the_spore_burst_at_the_point_of_impact() -> void:
	_arena(&"arcanum")
	_add_dummy(90.0)
	var at: Vector2 = Vector2(88.0, MoveKit.FLOOR_Y - 30.0)
	_hit(at)
	await _wait(10)
	_hit(at)
	await _wait(10)
	assert_int(Finisher.log.size()).override_failure_message("fired before the third hit").is_equal(0)
	_hit(at)
	assert_int(_fired(&"fin_spore_burst")).override_failure_message("log %s" % str(Finisher.log)).is_equal(1)
	assert_vector(Finisher.log[0]["pos"] as Vector2).is_equal(at.round())
	assert_str(String(Finisher.log[0]["weapon"])).is_equal("arcanum")
	# the counter restarted: two more do nothing
	_hit(at)
	_hit(at)
	assert_int(Finisher.log.size()).is_equal(1)
	# the finisher's own hit never counts as a hit of the string
	await _wait(60)
	assert_int(Finisher.log.size()).override_failure_message("the finisher's own hits fed the counter: %s" % str(Finisher.log)).is_equal(1)


func test_a_gap_of_more_than_90_frames_restarts_the_string_and_the_air_never_fires_it() -> void:
	_arena(&"arcanum")
	_add_dummy(90.0)
	var at: Vector2 = Vector2(88.0, MoveKit.FLOOR_Y - 30.0)
	_hit(at)
	_hit(at)
	await _wait(100)
	_hit(at)
	assert_int(Finisher.log.size()).override_failure_message("the string did not restart after a pause").is_equal(0)
	MoveKit.drop(_hero)
	_arena(&"arcanum", MoveKit.FLOOR_Y - 120.0)
	_add_dummy(90.0)
	await _wait(3)
	assert_bool(_hero.is_on_floor()).is_false()
	for i: int in 3:
		_hit(at)
	assert_int(Finisher.log.size()).override_failure_message("a finisher fired in the air (M1): %s" % str(Finisher.log)).is_equal(0)


func test_every_third_landed_arrow_fires_the_root_snare_at_the_targets_feet() -> void:
	_arena(&"sagitta")
	_add_dummy(120.0)
	await _wait(3)  # standing on the floor (M1: ground only)
	var at: Vector2 = Vector2(118.0, MoveKit.FLOOR_Y - 20.0)
	for i: int in 3:
		_hit(at)
	assert_int(_fired(&"fin_root_snare")).override_failure_message("log %s" % str(Finisher.log)).is_equal(1)
	var p: Vector2 = Finisher.log[0]["pos"] as Vector2
	assert_float(p.y).override_failure_message("the snare is at his feet, not at the arrow's height").is_equal_approx(_dummy.global_position.y, 1.0)
	assert_float(p.x).is_equal_approx(118.0, 1.0)


# ------------------------------------------------------------------ the sounds of the finishers
func test_one_tick_sound_per_thorn_as_it_rises_on_the_frame_of_that_thorn() -> void:
	_arena(&"ferrum")
	Finisher.fire(_hero, &"fin_thorns", _hero.global_position + Vector2(8.0, 0.0), 1, &"ferrum", &"thorns")
	await _wait(50)
	var ages: Array[int] = []
	for e: Dictionary in Finisher.sound_log:
		assert_str(String(e["id"])).is_equal("fin_thorns_tick")
		ages.append(int(e["age"]))
	var want: Array[int] = []
	for hf: int in ArcRects.hit_frames(&"fin_thorns"):
		want.append(int(floorf(float(hf) * 60.0 / ArcRects.fps(&"fin_thorns"))))
	assert_array(ages).override_failure_message("thorn ticks %s, thorns rise on %s" % [str(ages), str(want)]).is_equal(want)
	assert_int(ages.size()).is_greater_equal(5)
	# each tick went through the registry (round robin pool, logged with its files)
	var n: int = 0
	for e2: Dictionary in SoundCues.id_log:
		if e2["id"] == &"fin_thorns_tick":
			n += 1
	assert_int(n).is_equal(want.size())


func test_the_other_finishers_play_their_sound_on_their_hit_frame_and_the_path_hooks_are_called() -> void:
	_arena(&"umbra")
	for id: StringName in [&"fin_vine_whip", &"fin_spore_burst", &"fin_root_snare", &"fin_earth_spike"]:
		Finisher.sound_log.clear()
		Finisher.fire(_hero, id, _hero.global_position + Vector2(8.0, 0.0), 1, &"umbra", StringName(String(id).trim_prefix("fin_")))
		await _wait(80)
		assert_int(Finisher.sound_log.size()).override_failure_message("%s played %d sounds (want one per hit frame %d)" % [id, Finisher.sound_log.size(), ArcRects.hit_frames(id).size()]).is_equal(ArcRects.hit_frames(id).size())
	# no path yet: the base art and no extras (lane C replaces the base from tier 4)
	assert_str(String(UpgradePaths.finisher(&"umbra", &"fin_vine_whip"))).is_equal("fin_vine_whip")
	assert_int(UpgradePaths.finisher_extras(&"umbra").size()).is_equal(0)

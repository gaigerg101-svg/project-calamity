extends GdUnitTestSuite
## Run 22 lane A (item 4, GG_WANTS A11/F5: "pixelfx for attacks AND upgrades"): F2 FX > R22 TIER-UP LOOKS. Lane B's tier-up moment fires Loadout.tier_moment(weapon, tier) when a tier is bought;
## TierUpFx (a child of the hero) plays a distinct pixelfx look per weapon in the weapon's ramp (the big tiers 4 and 8 add a pulse), behind him, none of it gold. OFF = lane B's own burst.
## The signal itself arrives with lane B (r22b); here the node's play() is driven directly, and wired to the signal when the signal exists.

var _hero: Hero


func before_test() -> void:
	GameSettings.reset_store()
	F2Tunables.clear_for_test()
	Loadout.reset_to_defaults()
	Loadout.persist = false
	HeroHud.enabled = false
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)


func after_test() -> void:
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Loadout.reset_to_defaults()
	GameSettings.reset_store()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _fx() -> TierUpFx:
	_hero = MoveKit.arena(get_tree(), Vector2(0, MoveKit.FLOOR_Y), "crisp")
	var n: TierUpFx = _hero.get_node_or_null(^"TierUpFx") as TierUpFx
	assert_object(n).override_failure_message("the hero carries a TierUpFx").is_not_null()
	return n


func test_every_weapon_has_its_own_look_and_the_big_tiers_add_a_pulse() -> void:
	var seen: Dictionary = {}
	var lines: Array[String] = []
	for w: StringName in [&"ferrum", &"arcanum", &"sagitta"]:
		for t: int in range(2, 9):
			var ids: Array[StringName] = TierUpFx.looks_for(w, t)
			assert_int(ids.size()).is_equal(2 if TierUpFx.BIG_TIERS.has(t) else 1)
			for id: StringName in ids:
				assert_bool(FxSpawner.has_fx(id)).override_failure_message("missing " + String(id)).is_true()
				assert_bool(FxSpawner.draws_behind_hero(id)).is_true()
				assert_str(String(id)).contains(String(w))
				seen[id] = true
		lines.append("%-8s %s  (+ %s on tiers 4 and 8)" % [w, TierUpFx.LOOKS[w], TierUpFx.BIG[w]])
	print("R22A tier-up looks, 6 distinct sheets:\n  " + "\n  ".join(lines))
	assert_int(seen.size()).is_equal(6)
	assert_array(TierUpFx.looks_for(&"umbra", 3)).is_empty()  # the hidden daggers keep lane B's burst


func test_playing_a_tier_up_spawns_the_sheets_behind_him_and_off_spawns_none() -> void:
	var n: TierUpFx = _fx()
	await get_tree().physics_frame
	var before: int = TierUpFx.plays
	var got: Array[StringName] = n.play(&"ferrum", 4)
	assert_array(got).is_equal([&"hit_r22a_tierup_ferrum", &"hit_r22a_tierbig_ferrum"])
	assert_int(TierUpFx.plays).is_equal(before + 1)
	F2Tunables.set_value(TierUpFx.ROW, false)
	assert_array(n.play(&"arcanum", 3)).is_empty()
	F2Tunables.set_value(TierUpFx.ROW, true)
	assert_array(n.play(&"sagitta", 3)).is_equal([&"hit_r22a_tierup_sagitta"])


func test_the_node_listens_to_lane_bs_signal_when_it_exists() -> void:
	var n: TierUpFx = _fx()
	if not Loadout.has_signal(&"tier_moment"):
		return  # lane B's signal is not in this tree yet: wired when it merges (the lane check there runs this again)
	var before: int = TierUpFx.plays
	Loadout.emit_signal(&"tier_moment", &"ferrum", 3)
	assert_int(TierUpFx.plays).is_equal(before + 1)
	assert_bool(n.is_inside_tree()).is_true()


## Lane B's moment draws its own burst only while no look took over (TierUpMoment.default_fx): ON hands it over, OFF gives it back.
func test_the_look_takes_over_lane_bs_burst_while_on() -> void:
	if not ResourceLoader.exists(TierUpFx.MOMENT_SCRIPT):
		return
	var n: TierUpFx = _fx()
	await get_tree().physics_frame
	assert_bool(TierUpMoment.default_fx).override_failure_message("ON: lane B's plain burst should be off").is_false()
	F2Tunables.set_value(TierUpFx.ROW, false)
	n.play(&"ferrum", 3)
	assert_bool(TierUpMoment.default_fx).override_failure_message("OFF: lane B's burst is back").is_true()
	F2Tunables.set_value(TierUpFx.ROW, true)
	n.play(&"ferrum", 3)
	assert_bool(TierUpMoment.default_fx).is_false()

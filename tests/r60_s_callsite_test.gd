extends GdUnitTestSuite
## Run 60 lane S (the lead, 04:22): a safety pass on the call sites on main (F's menus: title.gd / pause_menu.gd / r60_credits.gd / r60_upgrades.gd;
## O's yard and spar; B's R59Boss.sfx). For every event a held key or a per-frame condition could fire, the WORST case for 600 ticks (one call every
## tick) stays inside its cap: voices (<= its row, <= 2), starts a second (the menu tick and the slider: 10, the locked tick's own 90 ms gate; the rest 3),
## the layer's max_live; the heartbeat through the host with a hero at 1 HP: one beat per 1.2 s. And with the row OFF, no call reaches a player:
## nothing logged, no player made, no host made, SoundCues' log untouched. Pins SOUND > R60 SFX on both sides (and every R60 row OFF in before_test).

const CALL_SITES: Array[StringName] = [
	&"ui_move", &"ui_slider", &"ui_confirm", &"ui_back", &"ui_blocked", &"game_start", &"upgrade_ready",  # F
	&"parry_throw", &"parry_return", &"plate_show", &"plank_drop", &"seren_tell_thrust", &"seren_tell_overhead", &"seren_blow", &"seren_chip",  # O
	&"class_pick_sword", &"class_pick_magic", &"class_pick_bow",  # O
	&"boss_strike", &"boss_mote", &"boss_gold_chime", &"boss_door", &"boss_kneel",  # B (R59Boss.sfx)
]
const PER_FRAME: Array[StringName] = [&"ui_move", &"ui_slider", &"lamp_lit", &"boss_mote", &"boss_strike", &"seren_blow", &"plank_drop", &"plate_show"]

var _hero: Node = null


func before_test() -> void:
	R60Scope.register_f2()
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	# R63S begin: Run 60's call sites are proven with lane S's R63 SFX pinned OFF (its own sounds stand in for some: tests/r63s_sfx_test)
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_SFX, false)
	# R63S end
	R60Sfx.reset_for_test()


func after_test() -> void:
	for id: StringName in R60Scope.ROWS:
		F2Tunables.set_value(id, false)
	R60Sfx.reset_for_test()
	if R60Sfx.host != null and is_instance_valid(R60Sfx.host):
		R60Sfx.host.free()
	R60Sfx.host = null
	if _hero != null and is_instance_valid(_hero):
		_hero.free()
	_hero = null


func _worst_case(id: StringName, via_boss: bool) -> Dictionary:
	R60Sfx.reset_for_test()
	var per_s: Dictionary = {}
	var most_voices: int = 0
	var most_live: int = 0
	for t: int in 600:
		R60Sfx.clock_override = 20000 + t
		var n0: int = R60Sfx.log.size()
		if via_boss:
			R59Boss.sfx(id)
		else:
			R60Sfx.play(id, float(t % 3) * 2.0)
		if R60Sfx.log.size() > n0:
			per_s[t / 60] = int(per_s.get(t / 60, 0)) + 1
		most_voices = maxi(most_voices, R60Sfx.voices_of(id))
		most_live = maxi(most_live, R60Sfx.live_count())
	var most: int = 0
	for s: Variant in per_s:
		most = maxi(most, int(per_s[s]))
	return {"per_s": most, "voices": most_voices, "live": most_live, "plays": R60Sfx.log.size()}


func test_per_frame_worst_case_inside_caps() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	for id: StringName in PER_FRAME:
		var e: Dictionary = R60Sfx.event(id)
		assert_bool(e.is_empty()).override_failure_message("%s missing from the table" % id).is_false()
		var r: Dictionary = _worst_case(id, String(id).begins_with("boss_"))
		var cap_s: int = 10 if id in [&"ui_move", &"ui_slider"] else 3
		assert_int(int(r["per_s"])).override_failure_message("%s: %d starts in one second (cap %d)" % [id, r["per_s"], cap_s]).is_less_equal(cap_s)
		assert_int(int(r["voices"])).override_failure_message("%s: %d voices" % [id, r["voices"]]).is_less_equal(mini(int(e.get("voices", 2)), 2))
		assert_int(int(r["live"])).is_less_equal(int(R60Sfx.data().get("max_live", 4)))
		assert_int(int(r["plays"])).override_failure_message("%s never played in 600 ticks" % id).is_greater(0)


func test_heartbeat_at_one_hp_for_600_ticks() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	var gs: GDScript = GDScript.new()
	gs.source_code = "extends Node\nvar hp: int = 1\nvar max_hp: int = 10\n"
	gs.reload()
	_hero = Node.new()
	_hero.set_script(gs)
	_hero.add_to_group(&"hero")
	get_tree().root.add_child(_hero)
	R60Sfx.boot()
	await get_tree().process_frame
	assert_bool(R60Sfx.host != null and R60Sfx.host.is_inside_tree()).is_true()
	R60Sfx.reset_for_test()
	var per_s: Dictionary = {}
	for t: int in 600:
		R60Sfx.clock_override = 40000 + t
		R60Sfx.host.call(&"_physics_process", 1.0 / 60.0)
	for e: Dictionary in R60Sfx.log:
		assert_str(String(e["id"])).is_equal("hero_low")
		per_s[int(e["tick"]) / 60] = int(per_s.get(int(e["tick"]) / 60, 0)) + 1
	assert_int(R60Sfx.log.size()).override_failure_message("heartbeats in 10 s: %d" % R60Sfx.log.size()).is_between(7, 9)
	for s: Variant in per_s:
		assert_int(int(per_s[s])).is_less_equal(1)
	_hero.set(&"hp", 10)  # back over 25 %: the beat stops
	var n: int = R60Sfx.log.size()
	for t: int in 300:
		R60Sfx.clock_override = 41000 + t
		R60Sfx.host.call(&"_physics_process", 1.0 / 60.0)
	assert_int(R60Sfx.log.filter(func(e: Dictionary) -> bool: return e["id"] == "hero_low").size()).is_equal(n)


func test_row_off_no_call_reaches_a_player() -> void:
	F2Tunables.set_value(R60Scope.ROW_SFX, false)
	SoundCues.id_log.clear()
	var pool0: int = R60Sfx._pool.size()
	for id: StringName in CALL_SITES:
		for t: int in 30:
			R60Sfx.clock_override = 60000 + t
			if String(id).begins_with("boss_"):
				R59Boss.sfx(id)
			else:
				assert_bool(R60Sfx.play(id)).override_failure_message("%s played with the row OFF" % id).is_false()
	R60Sfx.boot()
	assert_int(R60Sfx.log.size()).override_failure_message("plays logged with the row OFF").is_equal(0)
	assert_int(R60Sfx.dropped.size()).is_equal(0)
	assert_int(R60Sfx._pool.size()).override_failure_message("a player was made with the row OFF").is_equal(pool0)
	assert_bool(R60Sfx.host == null).override_failure_message("a host was made with the row OFF").is_true()
	assert_int(SoundCues.id_log.size()).override_failure_message("a reused locked sound was asked for with the row OFF").is_equal(0)


func test_every_call_site_event_is_in_the_table() -> void:
	for id: StringName in CALL_SITES:
		assert_bool(R60Sfx.has_event(id)).override_failure_message("%s is called on main but has no row in data/audio/r60_sfx.json" % id).is_true()

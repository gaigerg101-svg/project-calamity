extends GdUnitTestSuite
## Run 53 lane A: R53 AUDIO's rules. The bank holds no locked id and every file it names exists; the voice gate keeps <= 2 voices a sound,
## its minimum gap and <= 4 live one-shots (CLAUDE.md sound rule, REDTEAM 6); the new footsteps are claimed only inside R53Scope.audio()
## (OFF / outside the Snow: SoundCues' Run 52 path exactly, foot_stone never claimed); a hero blow adds ONE material layer (pitch within
## +/-2 semitones, +/-1 heavy); the ambience crossfades its bed over the bank's time and leaves the place when the scope goes.

var _rooms: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r53()
	F2Tunables.set_value(F2Tunables.R53_AUDIO, false)
	F2Tunables.set_value(F2Tunables.R53_WORLD_ANIM, false)
	# R63S begin: Run 53's foot surfaces are proven with lane S's R63 SFX pinned OFF (its snow step takes foot_snow: tests/r63s_sfx_test)
	R63Scope.register_f2()
	F2Tunables.set_value(R63Scope.ROW_SFX, false)
	# R63S end
	R53Scope.force = -1
	R53Sound.reset_for_test()
	R53Ambience.reset_for_test()


func after_test() -> void:
	for r: Node in _rooms:
		if is_instance_valid(r):
			r.free()
	_rooms.clear()
	R53Ambience.reset_for_test()
	R53Sound.reset_for_test()
	R53Hazards.screen_override = -1
	R53Scope.force = -1
	F2Tunables.end_test()


func test_bank_has_no_locked_id_and_every_file_exists() -> void:
	var locks: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gg_locks.json")) as Dictionary).get("sounds", {}) as Dictionary
	var snd: Dictionary = R53Sound.bank().get("sounds", {}) as Dictionary
	assert_int(snd.size()).is_greater(10)
	for id: Variant in snd.keys():
		assert_bool(locks.has(String(id))).override_failure_message("locked id in the R53 bank: %s" % id).is_false()
		for f: Variant in ((snd[id] as Dictionary).get("files", []) as Array):
			assert_bool(ResourceLoader.exists(String(f))).override_failure_message("missing %s" % f).is_true()
			assert_str(String(f)).starts_with("res://audio/r53/")
		assert_int(int((snd[id] as Dictionary).get("max_voices", 2))).is_less_equal(2)
	for b: Variant in (R53Sound.bank().get("beds", {}) as Dictionary).values():
		assert_bool(ResourceLoader.exists(String((b as Dictionary)["file"]))).is_true()


func test_voice_cap_two_per_sound() -> void:
	R53Sound.clock_override = 100
	assert_bool(R53Sound.gate("a", 1.0, 5, 0)).is_true()
	R53Sound.clock_override = 101
	assert_bool(R53Sound.gate("a", 1.0, 5, 0)).is_true()
	R53Sound.clock_override = 102
	assert_bool(R53Sound.gate("a", 1.0, 5, 0)).override_failure_message("a third voice of one sound").is_false()
	assert_str(String(R53Sound.dropped[R53Sound.dropped.size() - 1]["why"])).is_equal("voices")
	R53Sound.clock_override = 100 + 61  # the first voice (60 ticks) is over
	assert_bool(R53Sound.gate("a", 1.0, 5, 0)).is_true()


func test_min_gap_and_four_live() -> void:
	R53Sound.clock_override = 200
	assert_bool(R53Sound.gate("g", 0.1, 2, 300)).is_true()
	R53Sound.clock_override = 210
	assert_bool(R53Sound.gate("g", 0.1, 2, 300)).override_failure_message("inside the 300 ms gap").is_false()
	R53Sound.clock_override = 218
	assert_bool(R53Sound.gate("g", 0.1, 2, 300)).is_true()
	R53Sound.reset_for_test()
	R53Sound.clock_override = 300
	for k: String in ["k1", "k2", "k3", "k4"]:
		assert_bool(R53Sound.gate(k, 2.0, 2, 0)).is_true()
	assert_int(R53Sound.live_count()).is_equal(R53Sound.MAX_LIVE)
	assert_bool(R53Sound.gate("k5", 2.0, 2, 0)).override_failure_message("a fifth live one-shot").is_false()


func test_footsteps_claimed_only_in_scope() -> void:
	assert_bool(R53Sound.claims(&"foot_snow")).is_false()  # row OFF
	assert_bool(SoundCues.id_layers(&"foot_snow").is_empty()).is_true()  # HeroCombat then plays the locked stone step (Run 52)
	F2Tunables.set_value(F2Tunables.R53_AUDIO, true)
	R53Scope.force = 0  # the Hall, the Forest, a test room
	assert_bool(R53Sound.claims(&"foot_snow")).is_false()
	R53Scope.force = 1
	for id: StringName in [&"foot_snow", &"foot_ice", &"foot_wood"]:
		assert_bool(R53Sound.claims(id)).is_true()
		assert_bool(SoundCues.id_layers(id).is_empty()).is_false()
	assert_bool(R53Sound.claims(&"foot_stone")).is_false()  # locked: SoundCues' own, unchanged
	assert_bool(R53Sound.claims(&"hit_light")).is_false()
	SoundCues.play_id(null, &"foot_snow")
	assert_str(String(R53Sound.log[R53Sound.log.size() - 1]["id"])).is_equal("foot_snow")


func test_hit_layer_one_per_blow_in_range() -> void:
	F2Tunables.set_value(F2Tunables.R53_AUDIO, true)
	R53Scope.force = 1
	var v: Node2D = Node2D.new()
	v.name = "Victim"
	v.set_meta(&"r53_material", "ice")
	_rooms.append(v)
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.damage = 2
	R53Sound.clock_override = 1000
	var row: Dictionary = {"damage": 2}
	R53Sound.on_hit(null, v, info, row)
	assert_str(String(row.get("r53_layer", ""))).is_equal("hit_ice")
	var p: float = float(R53Sound.log[R53Sound.log.size() - 1]["pitch"])
	assert_float(p).is_between(pow(2.0, -2.0 / 12.0) - 0.001, pow(2.0, 2.0 / 12.0) + 0.001)
	R53Sound.on_hit(null, v, info, {"damage": 2})  # the same tick: no second layer on one target
	assert_int(R53Sound.hit_log.size()).is_equal(1)
	info.team = &"enemy"  # an enemy blow (on the hero): no layer
	R53Sound.clock_override = 2000
	R53Sound.on_hit(null, v, info, {"damage": 2})
	assert_int(R53Sound.hit_log.size()).is_equal(1)
	info.team = &"hero"
	info.crit = true
	R53Sound.clock_override = 3000
	R53Sound.on_hit(null, v, info, {"damage": 6})
	var e: Dictionary = R53Sound.hit_log[R53Sound.hit_log.size() - 1]
	assert_bool(bool(e["heavy"])).is_true()
	assert_float(float(R53Sound.log[R53Sound.log.size() - 1]["pitch"])).is_between(pow(2.0, -1.0 / 12.0) - 0.001, pow(2.0, 1.0 / 12.0) + 0.001)


func test_bed_crossfades_and_leaves() -> void:
	F2Tunables.set_value(F2Tunables.R53_AUDIO, true)
	R53Scope.force = 1
	var room: Node2D = Node2D.new()
	_rooms.append(room)
	var amb: R53Ambience = R53Ambience.ensure(null)
	amb.enter(room, "snow", "trail", R53Audio.config("snow", {}))
	amb.step(5.0)
	assert_float(amb._a_lvl).is_equal(1.0)
	amb.enter(room, "snow", "falls", R53Audio.config("snow", {"bed": "falls"}))
	var xf: float = float((R53Sound.bank()["timing"] as Dictionary)["bed_xfade_s"])
	amb.step(xf * 0.5)
	assert_float(amb._a_lvl).is_equal_approx(0.5, 0.01)  # half way through the crossfade: both beds at half
	assert_float(amb._b_lvl).is_equal_approx(0.5, 0.01)
	amb.step(xf * 0.5 + 0.01)
	assert_float(amb._b_lvl).is_equal(1.0)
	assert_str(amb._b_id).is_equal("falls")
	R53Scope.force = 0  # out of the Snow (no tree here: treated as a scene that is not the Snow after the grace)
	for i: int in 100:
		if not is_instance_valid(amb) or amb.is_queued_for_deletion():
			break
		amb.step(1.0 / 60.0)
	assert_bool(amb.leaving).is_true()
	assert_bool(R53Ambience.log.has("leave")).is_true()


func test_enemy_tells_only_where_the_data_is_silent() -> void:
	R53Sound.clock_override = 4000
	assert_bool(R53Sound.enemy_sound(null, null, &"snow_pilgrim", &"tell")).is_true()
	assert_str(String(R53Sound.log[R53Sound.log.size() - 1]["id"])).is_equal("tell_ice")
	assert_bool(R53Sound.enemy_sound(null, null, &"snow_pilgrim", &"attack")).is_false()  # no row: silent as before
	assert_bool(R53Sound.enemy_sound(null, null, &"ichor_thrall", &"tell")).is_false()  # a Forest kind: never
	var es: Dictionary = R53Sound.bank()["enemy_sounds"] as Dictionary
	for eid: Variant in es.keys():
		if String(eid).begins_with("_"):
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies/%s.json" % eid)) as Dictionary
		for what: Variant in (es[eid] as Dictionary).keys():
			var named: String = String((data.get("sounds", {}) as Dictionary).get(String(what), ""))
			assert_str(named).override_failure_message("%s %s already has %s: the bank must not shadow it" % [eid, what, named]).is_empty()
			assert_bool(R53Sound.sound(StringName(String((es[eid] as Dictionary)[what]))).is_empty()).is_false()


func _fake(group: StringName) -> Node2D:
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar state: int = 0\nvar warn: float = 0.0\nvar lit: bool = false\n"
	s.reload()
	var n: Node2D = Node2D.new()
	n.set_script(s)
	n.add_to_group(group)
	return n


func test_hazards_sound_on_their_own_state_changes() -> void:
	F2Tunables.set_value(F2Tunables.R53_AUDIO, true)
	R53Scope.force = 1
	R53Hazards.screen_override = 1
	var room: Node2D = Node2D.new()
	_rooms.append(room)
	add_child(room)
	var ic: Node2D = _fake(&"icicle")
	var th: Node2D = _fake(&"thin_ice")
	var cr: Node2D = _fake(&"crumble_ledge")
	var cr2: Node2D = _fake(&"crumble_ledge")
	var br: Node2D = _fake(&"brazier")
	for n: Node2D in [ic, th, cr, cr2, br]:
		room.add_child(n)
	cr.set_meta(&"r53_hero_on", true)  # he stands on cr; cr2 cycles on its own
	var hz: R53Hazards = R53Hazards.attach(room)
	R53Sound.clock_override = 100
	hz.tick()  # first sight: nothing sounds
	assert_array(hz.heard).is_empty()
	ic.set("state", 1)
	th.set("warn", 0.5)
	cr.set("state", 1)
	cr2.set("state", 1)
	br.set("lit", true)
	R53Sound.clock_override = 101
	hz.tick()
	assert_array(hz.heard).contains_exactly_in_any_order(["haz_crack", "haz_strain", "haz_rubble", "brazier_ignite"])  # cr2: not his, silent
	ic.set("state", 4)
	th.set("state", 1)
	cr.set("state", 2)
	cr2.set("state", 2)
	R53Sound.clock_override = 121  # the next step of each cycle: a different sound of the same object still plays
	hz.tick()
	assert_array(hz.heard.slice(4)).contains_exactly_in_any_order(["haz_shatter", "haz_shatter", "haz_drop"])
	ic.set("state", 0)
	th.set("state", 0)
	cr.set("state", 0)
	R53Sound.clock_override = 200
	hz.tick()
	ic.set("state", 1)
	cr.set("state", 1)
	R53Sound.clock_override = 201  # within 4 s of the same sound of the same object: held back
	hz.tick()
	assert_int(hz.heard.size()).is_equal(7)
	assert_int(hz.skipped).is_equal(2)
	ic.set("state", 0)
	R53Sound.clock_override = 500
	hz.tick()
	ic.set("state", 1)
	R53Hazards.screen_override = 0  # off screen: silent
	R53Sound.clock_override = 501
	hz.tick()
	assert_int(hz.heard.size()).is_equal(7)
	var vent: Node2D = _fake(&"hot_vent")
	room.add_child(vent)
	R53Hazards.screen_override = 1
	hz.tick()
	vent.set("state", 1)
	R53Sound.clock_override = 600
	hz.tick()
	vent.set("state", 2)
	R53Sound.clock_override = 630
	hz.tick()
	assert_array(hz.heard.slice(7)).contains_exactly(["vent_tell", "vent_blow"])
	R53Hazards.screen_override = -1


func test_music_flows_by_sub_area_and_gives_way_under_the_whiteout() -> void:
	F2Tunables.set_value(F2Tunables.R53_AUDIO, true)
	R53Scope.force = 1
	var s: GDScript = GDScript.new()
	s.source_code = "extends Node2D\nvar sub: String = \"s1\"\nvar gust: float = 0.0\n"
	s.reload()
	var room: Node2D = Node2D.new()
	room.set_script(s)
	_rooms.append(room)
	var amb: R53Ambience = R53Ambience.ensure(null)
	var cfg: Dictionary = R53Audio.config("snow", JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_r53/snow/trail.json")) as Dictionary)
	amb.enter(room, "snow", "trail", cfg)
	amb.step(5.0)
	assert_float(amb.music_lvl).is_equal(1.0)
	assert_float(amb.music_p.volume_db).is_equal_approx(-12.0, 0.01)
	room.set("gust", 1.0)  # the whiteout: the tune gives way to the howl
	amb.step(1.0)
	assert_float(amb.music_p.volume_db).is_equal_approx(-12.0 + linear_to_db(0.25), 0.05)
	assert_float(amb.gust_p.volume_db).is_greater(-20.0)
	room.set("gust", 0.0)
	room.set("sub", "s3")  # a bed-only sub-area: the music fades out over 2 s
	amb.step(1.0)
	assert_float(amb.music_lvl).is_equal_approx(0.5, 0.01)
	amb.step(1.5)
	assert_float(amb.music_lvl).is_equal(0.0)
	assert_float(amb.music_p.volume_db).is_equal(R53Ambience.SILENT_DB)

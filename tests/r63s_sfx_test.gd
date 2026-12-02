extends GdUnitTestSuite
## Run 63 lane S (SOUND > R63 SFX, R63Audio.sfx()): GG's el63 set through R63Sfx (game/audio/r63/r63_sfx.gd). Pins R60 SFX, R61 SFX and the R63
## rows on both sides from the first commit.
## (1) OFF: nothing plays, nothing is logged, no foot is taken, no boss hurt is held back; (2) the table: every event's takes exist, every boss
## moment names an event that exists, no event is a locked id or plays a locked file; (3) a boss hit at most 8 a second and 2 voices; (4) a hurt
## every 4th hit at most once every 1.2 s (a heavy hit any time the 1.2 s allows); (5) a hit or hurt waits 250 ms after a boss tell (it never
## hides one); (6) a move this table names takes the strike (covers_move), the others stay Run 61's.

var _keep: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R61Scope.register_f2()
	R63Scope.register_f2()
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	F2Tunables.set_value(R61Scope.ROW_SFX, true)
	F2Tunables.set_value(R63Scope.ROW_SFX, false)
	F2Tunables.set_value(R63Scope.ROW_STEPS_ALL, false)
	R63Sfx.reset_for_test()
	R61Sfx.reset_for_test()
	R60Sfx.reset_for_test()


func after_test() -> void:
	for n: Node in _keep:
		if n != null and is_instance_valid(n):
			n.free()
	_keep.clear()
	R63Sfx.reset_for_test()
	R61Sfx.reset_for_test()
	R60Sfx.reset_for_test()
	F2Tunables.set_value(R63Scope.ROW_SFX, false)
	F2Tunables.set_value(R63Scope.ROW_STEPS_ALL, false)
	F2Tunables.set_value(R63Scope.ROW_AMBIENCE, false)
	F2Tunables.set_value(R61Scope.ROW_SFX, false)
	F2Tunables.set_value(R60Scope.ROW_SFX, false)


func _stand_in() -> Node:
	var n: Node = Node.new()
	n.name = "R63sStandIn"
	add_child(n)
	_keep.append(n)
	return n


func test_off_plays_nothing() -> void:
	assert_bool(R63Sfx.on()).is_false()
	var b: Node = _stand_in()
	R63Sfx.boss_hit(b, 30, &"iron")
	assert_bool(R63Sfx.play(&"iron_hit")).is_false()
	assert_bool(R63Sfx.takes_foot(&"foot_snow")).is_false()
	assert_bool(R63Sfx.covers_move(&"iron", &"ram")).is_false()
	assert_bool(R63Sfx.rimefang_kind("slam")).is_false()
	assert_int(R63Sfx.log.size()).is_equal(0)


func test_table_takes_exist_and_never_a_locked_sound() -> void:
	var d: Dictionary = R63Sfx.data()
	var evs: Dictionary = d.get("events", {}) as Dictionary
	assert_int(evs.size()).is_greater_equal(90)
	var locks: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/gg_locks.json")) as Dictionary).get("sounds", {}) as Dictionary
	for id: String in evs.keys():
		assert_bool(locks.has(id)).override_failure_message("%s is a locked id" % id).is_false()
		var files: Array = (evs[id] as Dictionary).get("files", []) as Array
		assert_int(files.size()).override_failure_message("%s has no take" % id).is_greater(0)
		assert_int(int((evs[id] as Dictionary).get("voices", 9))).is_less_equal(2)
		for f: Variant in files:
			# the ambience beds play GG's own files as they are (a trim would break his seamless loop); every other take is a made copy
			assert_str(String(f)).starts_with("res://audio/sfx/el63/amb_" if id.begins_with("amb_") else "res://audio/r63/sfx/")
			assert_bool(ResourceLoader.exists(String(f))).override_failure_message("missing take %s" % f).is_true()
	for boss: String in ["sapheart", "serpent", "rimefang", "iron", "headmaster"]:
		var row: Dictionary = (d["bosses"] as Dictionary)[boss] as Dictionary
		for what: String in ["hit", "hurt", "stagger"]:
			assert_bool(evs.has(String(row[what]))).override_failure_message("%s %s" % [boss, what]).is_true()
		for grp: String in ["moves", "start", "kinds"]:
			for k: Variant in (row.get(grp, {}) as Dictionary).values():
				assert_bool(evs.has(String(k))).override_failure_message("%s %s -> %s" % [boss, grp, k]).is_true()
	for surf: Variant in (d["steps"] as Dictionary).values():
		assert_bool(evs.has(String((surf as Dictionary)["step"]))).is_true()
		assert_bool(evs.has(String((surf as Dictionary)["land"]))).is_true()


## SOUND > R63 AMBIENCE: the bed by the director's zone, a crossfade at a change, none where the table names none; OFF (or R63 SFX OFF) no bed.
func test_ambience_by_zone() -> void:
	assert_bool(R63Audio.ambience()).is_false()
	F2Tunables.set_value(R63Scope.ROW_AMBIENCE, true)
	assert_bool(R63Audio.ambience()).override_failure_message("ambience without R63 SFX").is_false()
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	assert_bool(R63Audio.ambience()).is_true()
	assert_str(String(R63Ambience.bed_for(&"snow"))).is_equal("amb_snow_wind")
	assert_str(String(R63Ambience.bed_for(&"final_boss"))).is_equal("amb_hall")
	assert_str(String(R63Ambience.bed_for(&"yard"))).is_equal("")
	var a: R63Ambience = R63Ambience.new()
	add_child(a)
	_keep.append(a)
	a.zone_override = &"forest"
	a._process(0.6)
	a.zone_override = &"wasteland"
	a._process(0.6)
	a.zone_override = &"title"
	a._process(0.6)
	assert_int(a.log.size()).is_equal(3)
	assert_str(a.log[1].get_slice(" ", 1)).is_equal("amb_wasteland")
	assert_str(a.log[2].get_slice(" ", 1)).is_equal("")
	F2Tunables.set_value(R63Scope.ROW_AMBIENCE, false)


## The other lanes' new moments, by their own logs: a new entry plays its table event once, the log's history is never replayed, a moment
## the table does not name stays silent; every moment names an event that exists.
func test_moments_by_log() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	var mo: Dictionary = R63Sfx.data().get("moments", {}) as Dictionary
	for k: Variant in mo.keys():
		if not String(k).begins_with("_"):
			assert_bool(R63Sfx.event(StringName(String((mo[k] as Array)[0]))).is_empty()).override_failure_message("moment %s" % k).is_false()
	var host: Node = (load("res://game/audio/r60/r60_sfx_host.gd") as GDScript).new() as Node
	var arr: Array[String] = ["seal:old", "clear"]
	R63Sfx.clock_override = 9000
	host.call(&"_r63_tail_log", "hex", arr, mo)  # first sight: the history is not replayed
	assert_int(R63Sfx.log.size()).is_equal(0)
	arr.append("tell:hex_a")
	arr.append("seal:hex_a")
	host.call(&"_r63_tail_log", "hex", arr, mo)
	var ids: Array[String] = []
	for e: Dictionary in R63Sfx.log:
		ids.append("%s:%s" % [e["what"], e["id"]])
	assert_str(JSON.stringify(ids)).is_equal(JSON.stringify(["hex_seal:boss_phase_sting"]))  # the tell stays silent (its move start sounds)
	host.free()


class FakeCard:
	extends Node
	var t: int = 0


## G's results card: the grade lands at R63Card.GRADE_AT, the medal stamps at STAMP_AT, once each per card.
func test_card_grade_and_medal_once() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	var host: Node = (load("res://game/audio/r60/r60_sfx_host.gd") as GDScript).new() as Node
	var card: FakeCard = FakeCard.new()
	add_child(card)
	_keep.append(card)
	var keep_up: Node = R63Grades.card_up if is_instance_valid(R63Grades.card_up) else null  # (the lead 04:25: another suite may leave a freed card here)
	R63Grades.card_up = card
	var whats: Array[String] = []
	for t: int in [10, R63Card.GRADE_AT, R63Card.GRADE_AT + 5, R63Card.STAMP_AT, R63Card.STAMP_AT + 10]:
		card.t = t
		R63Sfx.clock_override = 10000 + t * 3
		host.call(&"_r63_watch_moments")
	for e: Dictionary in R63Sfx.log:
		whats.append(String(e["what"]))
	R63Grades.card_up = keep_up
	host.free()
	assert_str(JSON.stringify(whats)).is_equal(JSON.stringify(["card_grade", "card_medal"]))


## C: the weapon tiers' sounds by the tier and the path; tier 1 (the story) silent; every named event exists.
func test_weapon_tier_sounds() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	var tiers: Dictionary = R63Sfx.data().get("tiers", {}) as Dictionary
	for w: String in ["ferrum", "arcanum", "sagitta"]:
		for k: Variant in (tiers[w] as Dictionary).keys():
			var v: Variant = (tiers[w] as Dictionary)[k]
			for e: Variant in (v as Array if v is Array else [v]):
				assert_bool(R63Sfx.event(StringName(String(e))).is_empty()).override_failure_message("%s %s %s" % [w, k, e]).is_false()
	var foe: Node = _stand_in()
	WeaponTiers.forced[&"ferrum"] = 1
	assert_str(String(R63Sfx.tier_hit(foe, &"ferrum"))).is_equal("")
	WeaponTiers.forced[&"ferrum"] = 2
	R63Sfx.clock_override = 20000
	assert_str(String(R63Sfx.tier_hit(foe, &"ferrum"))).is_equal("up_sword_tempered")
	WeaponTiers.forced[&"arcanum"] = 3
	assert_str(String(R63Sfx.tier_hit(foe, &"arcanum"))).is_equal("up_magic_pale")
	WeaponTiers.forced[&"sagitta"] = 5
	UpgradePaths.pick(&"sagitta", &"a")
	assert_str(String(R63Sfx.tier_hit(foe, &"sagitta"))).is_equal("up_bow_frost")
	UpgradePaths.pick(&"sagitta", &"b")
	assert_str(String(R63Sfx.tier_hit(foe, &"sagitta"))).is_equal("up_bow_spirit")
	UpgradePaths.clear_picks()
	WeaponTiers.clear_forced()


func test_boss_hit_at_most_8_a_second_and_2_voices() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	var went: int = 0
	for t: int in 60:
		R63Sfx.clock_override = 1000 + t
		if R63Sfx.play(&"rimefang_hit", &"rimefang", &"hit"):
			went += 1
	assert_int(went).is_less_equal(8)
	assert_int(went).is_greater_equal(4)  # the 2-voice cap holds some back (each take ~0.4 s)
	R63Sfx.clock_override = 1059
	var live: int = 0
	for end_v: Variant in (R63Sfx._voices.get(&"rimefang_hit", []) as Array):
		if int(end_v) > 1059:
			live += 1
	assert_int(live).is_less_equal(2)


func test_hurt_every_4th_at_most_once_in_1_2s() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	var b: Node = _stand_in()
	for i: int in 12:
		R63Sfx.clock_override = 2000 + i * 12  # a hit every 0.2 s
		R63Sfx.boss_hit(b, 1, &"iron")
	var hurts: Array = []
	var hits: int = 0
	for e: Dictionary in R63Sfx.log:
		if String(e["what"]) == "hurt":
			hurts.append(e)
		if String(e["what"]) == "hit" and bool(e["went"]):
			hits += 1
	assert_int(hits).is_greater_equal(8)  # every hit asks; the 2-voice cap (a take ~0.42 s at 5 hits a second) holds a few back
	var went: Array = hurts.filter(func(e: Dictionary) -> bool: return bool(e["went"]))
	assert_int(hurts.size()).is_equal(3)  # asked at the 4th, 8th, 12th hit
	assert_int(went.size()).is_equal(2)  # the 8th came 0.8 s after the 4th: held back
	assert_int(int((went[1] as Dictionary)["tick"]) - int((went[0] as Dictionary)["tick"])).is_greater_equal(72)


func test_hit_waits_after_a_boss_tell() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	R63Sfx.clock_override = 5000
	R61Sfx.log.append({"id": "rimefang_tell", "kind": "rimefang", "what": "tell", "tick": 4995, "went": true})
	assert_bool(R63Sfx.play(&"rimefang_hit", &"rimefang", &"hit")).is_false()
	assert_str(String((R63Sfx.log.back() as Dictionary)["why"])).is_equal("tell")
	R63Sfx.clock_override = 4995 + 16
	assert_bool(R63Sfx.play(&"rimefang_hit", &"rimefang", &"hit")).is_true()


func test_moves_named_take_the_strike() -> void:
	F2Tunables.set_value(R63Scope.ROW_SFX, true)
	assert_bool(R63Sfx.covers_move(&"iron", &"ram")).is_true()
	assert_bool(R63Sfx.covers_move(&"iron", &"lead_shot")).is_true()
	assert_bool(R63Sfx.covers_move(&"headmaster", &"crook_turn")).is_true()
	assert_bool(R63Sfx.covers_move(&"headmaster", &"lantern_motes")).is_false()  # GG's el61 lanterns stay
	assert_bool(R63Sfx.covers_move(&"serpent", &"lunge")).is_false()  # GG's el61 bite stays
	assert_bool(R63Sfx.covers_move(&"sapheart", &"root_row")).is_false()  # GG's el61 roots stay
	assert_bool(R63Sfx.replaces(&"boss_kneel")).is_true()  # the Headmaster's kneel: his el63 stagger answers, Run 60's take gives way
	assert_bool(R63Sfx.replaces(&"boss_tell_crook_sweep")).is_false()
	R63Sfx.clock_override = 7000
	assert_bool(R63Sfx.rimefang_kind("slam")).is_true()
	assert_bool(R63Sfx.rimefang_kind("pounce")).is_false()  # GG's el61 pounce stays

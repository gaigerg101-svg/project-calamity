extends GdUnitTestSuite
## Run 61 lane S (N10 enemy sounds, the frame's sounds, N12's game-over hook). Pins SOUND > R61 SFX and SOUND > R60 SFX on BOTH sides in every case.
##   * OFF: R61Sfx does nothing (false, no log) whatever the table says;
##   * the table: every event's takes load and sit under audio/r61/sfx/; every cell TODAY_D listed empty (40 over 21 kinds) is named, each by its OWN event
##     (no event shared between two kinds); Rimefang's tell / attack / die are named;
##   * a kind whose data names its own sound keeps it (covers() false); an empty cell is this layer's (covers() true);
##   * the caps: an event asked every tick for 10 s sounds at most 3 times a second and never more than 2 voices; the layer never more than max_live 4;
##   * N12: Music.r61s_death_screen(true) starts ost_13_game_over at once (once), drops the world's level to 0 and is not a menu duck; (false) ends it.

const EMPTY_CELLS: Dictionary = {  ## TODAY_D (1 Dec): the 40 empty cells
	"snow_pilgrim": ["attack", "hurt"], "snow_warden": ["attack", "hurt"], "snow_wisp": ["attack", "hurt"], "snow_cub": ["attack", "hurt"],
	"snow_ram": ["attack", "hurt"], "snow_bell": ["hurt"], "snow_stump": ["attack", "hurt"], "snow_tortoise": ["attack", "hurt"],
	"fencer_r54": ["tell", "attack", "hurt"], "cantor_r55": ["tell", "attack", "hurt"],
	"forest_logroller": ["tell", "attack"], "forest_hanging_husk": ["tell", "attack"], "forest_sap_lurker": ["tell", "attack"],
	"forest_gold_bloom": ["tell", "attack"], "forest_lantern_bloom": ["tell", "attack"], "forest_mawroot": ["attack"], "forest_rot_crow": ["attack"],
	"forest_sporemoth": ["tell"], "wl_mule": ["hurt"], "wl_kite": ["attack", "hurt"], "sapper_r55": ["tell", "attack", "hurt"],
}


class FakeEnemy:
	extends Node
	var enemy_id: StringName = &""
	var data: Dictionary = {}


func before_test() -> void:
	R60Scope.register_f2()
	R61Scope.register_f2()
	_rows(false, false)
	R60Sfx.reset_for_test()
	R61Sfx.reset_for_test()


func after_test() -> void:
	_rows(false, false)
	R60Sfx.reset_for_test()
	R61Sfx.reset_for_test()
	if R60Sfx.host != null and is_instance_valid(R60Sfx.host):
		R60Sfx.host.free()
	R60Sfx.host = null
	if Music.ost != null:
		Music.ost.r61s_death_open = false
		Music.ost.menu_override = -1
	F2Tunables.set_value(R60Scope.ROW_SFX, F2Tunables.R60_SFX_DEFAULT)
	F2Tunables.set_value(R61Scope.ROW_SFX, F2Tunables.R61_SFX_DEFAULT)


func _rows(r61: bool, r60: bool) -> void:
	F2Tunables.set_value(R61Scope.ROW_SFX, r61)
	F2Tunables.set_value(R60Scope.ROW_SFX, r60)


func _enemy(kind: String, sounds: Dictionary = {}) -> FakeEnemy:
	var e: FakeEnemy = FakeEnemy.new()
	e.enemy_id = StringName(kind)
	e.data = {"sounds": sounds}
	return auto_free(e)


func test_off_does_nothing() -> void:
	_rows(false, true)
	assert_bool(R61Sfx.on()).is_false()
	assert_bool(R61Sfx.enemy_sound(_enemy("snow_pilgrim"), &"attack")).is_false()
	assert_bool(R61Sfx.boss(&"rimefang", &"tell")).is_false()
	assert_bool(R61Sfx.ui(&"ui_skip_room")).is_false()
	assert_array(R61Sfx.log).is_empty()
	_rows(true, false)  # R61 extends the R60 layer: with R60 SFX OFF it is silent too
	assert_bool(R61Sfx.on()).is_false()
	assert_bool(R61Sfx.enemy_sound(_enemy("snow_pilgrim"), &"attack")).is_false()


func test_every_empty_cell_has_its_own_sound() -> void:
	_rows(true, true)
	var used: Dictionary = {}
	var n: int = 0
	for kind: String in EMPTY_CELLS:
		for what: String in (EMPTY_CELLS[kind] as Array):
			var ev: StringName = R61Sfx.enemy_event(StringName(kind), StringName(what))
			assert_str(String(ev)).override_failure_message("%s %s has no sound" % [kind, what]).is_not_empty()
			assert_bool(used.has(ev)).override_failure_message("%s is shared" % ev).is_false()
			used[ev] = true
			assert_bool(R61Sfx.covers(_enemy(kind), StringName(what))).is_true()
			n += 1
	assert_int(n).is_equal(40)
	for what: String in ["tell", "attack", "die"]:
		assert_str(String(R61Sfx.enemy_event(&"rimefang", StringName(what)))).is_not_empty()


func test_every_take_loads() -> void:
	var events: Dictionary = R61Sfx.data().get("events", {}) as Dictionary
	assert_int(events.size()).is_greater_equal(48)
	for id: String in events:
		var e: Dictionary = events[id] as Dictionary
		var files: Array = e.get("files", []) as Array
		assert_int(files.size()).is_greater(0)
		var el: bool = String(e.get("src", "")) == "el61"
		if el:
			assert_int((e.get("files_db", []) as Array).size()).is_equal(files.size())  # a gain per take (GG's files are never re-written)
		for f: Variant in files:
			assert_str(String(f)).starts_with("res://audio/sfx/el61/" if el else "res://audio/r61/sfx/")
			assert_bool(ResourceLoader.exists(String(f))).override_failure_message("missing %s" % f).is_true()
			var st: AudioStream = load(String(f)) as AudioStream
			assert_object(st).is_not_null()
			assert_float(st.get_length()).is_between(0.1, 6.0)
		assert_int(int(e.get("voices", 2))).is_less_equal(2)
		assert_int(int(e.get("gap_ms", 334))).is_greater_equal(334 if not id.begins_with("ui_") else 100)


func test_the_data_sound_wins() -> void:
	_rows(true, true)
	assert_bool(R61Sfx.covers(_enemy("fencer_r54", {"attack": "enemy_duelist_thrust"}), &"attack")).is_false()  # a kind's own data sound wins
	assert_bool(R61Sfx.covers(_enemy("fencer_r54", {"attack": ""}), &"attack")).is_true()
	assert_bool(R61Sfx.covers(_enemy("fencer_r54", {"die": "enemy_die"}), &"die")).is_true()  # the generic death gives way to the kind's own
	assert_bool(R61Sfx.covers(_enemy("snow_pilgrim", {"attack": "enemy_pilgrim_shove"}), &"attack")).is_true()  # GG's set (over_data) wins over a shared sound
	assert_bool(R61Sfx.covers(_enemy("snow_pilgrim", {"attack": "cast_sagitta_quick"}), &"attack")).is_false()  # never over a LOCKED sound
	assert_bool(R61Sfx.covers(_enemy("some_kind_not_in_the_table"), &"attack")).is_false()  # Run 60 exactly


func test_gg_set_first_where_it_has_a_file() -> void:
	_rows(true, true)
	for kind: String in ["snow_pilgrim", "snow_warden", "snow_wisp", "snow_cub", "snow_ram", "snow_bell", "snow_stump", "snow_tortoise", "forest_root_thrall",
			"forest_mawroot", "forest_rot_crow", "wl_trooper", "wl_grenadier", "wl_mule", "wl_kite", "forest_sporemoth", "forest_burrow_maw"]:
		for what: String in ["tell", "attack", "die"]:
			var ev: StringName = R61Sfx.enemy_event(StringName(kind), StringName(what))
			assert_str(String(ev)).override_failure_message("%s %s" % [kind, what]).starts_with("el_")
	for kind: String in ["fencer_r54", "cantor_r55", "sapper_r55", "forest_logroller", "forest_hanging_husk", "forest_sap_lurker", "forest_gold_bloom", "forest_lantern_bloom"]:
		assert_str(String(R61Sfx.enemy_event(StringName(kind), &"attack"))).override_failure_message(kind).is_equal(kind + "_attack")  # no file of his: this run's own


func test_soak_every_kind_fires_all_three_inside_the_caps() -> void:
	_rows(true, true)
	var enemies: Dictionary = R61Sfx.data().get("enemies", {}) as Dictionary
	var t: int = 5000
	var by: Dictionary = {}
	for kind: String in enemies:
		var en: FakeEnemy = _enemy(kind)
		for what: String in ["tell", "attack", "hurt", "die"]:
			if R61Sfx.enemy_event(StringName(kind), StringName(what)) == &"":
				continue
			for rep: int in 30:  # 30 asks a tick apart: at most 2 voices, at most 3 starts a second
				R60Sfx.clock_override = t
				R61Sfx.enemy_sound(en, StringName(what))
				if not R61Sfx.log.is_empty() and bool(R61Sfx.log.back()["went"]) and int(R61Sfx.log.back()["tick"]) == t:
					by["%s/%s" % [kind, what]] = int(by.get("%s/%s" % [kind, what], 0)) + 1
				assert_int(R60Sfx.voices_of(R61Sfx.enemy_event(StringName(kind), StringName(what)))).is_less_equal(2)
				assert_int(R60Sfx.live_count()).is_less_equal(4)
				t += 1
			t += 400  # the layer quiet again
	for kind: String in enemies:
		for what: String in ["tell", "attack", "die"]:
			if R61Sfx.enemy_event(StringName(kind), StringName(what)) != &"":
				var n: int = int(by.get("%s/%s" % [kind, what], 0))
				assert_int(n).override_failure_message("%s %s fired %d" % [kind, what, n]).is_between(1, 2)  # fired, and 30 asks in half a second gave at most 2


func test_caps_hold() -> void:
	_rows(true, true)
	var ev: StringName = R61Sfx.enemy_event(&"snow_cub", &"hurt")
	var starts: Array[int] = []
	for t: int in 600:
		R60Sfx.clock_override = 1000 + t
		var before: int = R60Sfx.log.size()
		R61Sfx.play(ev)
		R61Sfx.play(R61Sfx.enemy_event(&"snow_cub", &"attack"))
		R61Sfx.play(R61Sfx.enemy_event(&"snow_ram", &"hurt"))
		R61Sfx.play(R61Sfx.enemy_event(&"snow_ram", &"attack"))
		R61Sfx.play(R61Sfx.enemy_event(&"snow_wisp", &"attack"))
		for i: int in range(before, R60Sfx.log.size()):
			if String(R60Sfx.log[i]["id"]) == String(ev):
				starts.append(1000 + t)
		assert_int(R60Sfx.voices_of(ev)).is_less_equal(2)
		assert_int(R60Sfx.live_count()).is_less_equal(4)
	var worst: int = 0
	for i: int in starts.size():
		var c: int = 0
		for j: int in range(i, starts.size()):
			if starts[j] - starts[i] < 60:
				c += 1
		worst = maxi(worst, c)
	assert_int(worst).is_less_equal(3)
	assert_int(starts.size()).is_greater(20)


func test_gg_boss_set_and_no_desire() -> void:
	_rows(true, true)
	var want: Dictionary = {&"rimefang": [&"intro", &"pounce", &"claw", &"rage", &"die"], &"iron": [&"intro", &"slam", &"cannon", &"rage", &"die"],
		&"serpent": [&"intro", &"bite", &"die"], &"sapheart": [&"intro", &"roots", &"die"], &"headmaster": [&"intro", &"slam", &"lanterns", &"rage", &"die"],
		&"all": [&"name_card", &"boom"]}
	for b: StringName in want:
		for m: StringName in (want[b] as Array):
			var ev: StringName = R61Sfx.boss_event(b, m)
			assert_str(String(ev)).override_failure_message("%s %s" % [b, m]).starts_with("el_boss_")
			assert_float(R61Sfx.event_len(ev)).is_greater(0.1)
	assert_str(String(R61Sfx.boss_event(&"rimefang", &"tell"))).is_equal("rimefang_tell")  # her tells: this run's take
	assert_bool((R61Sfx.data().get("bosses", {}) as Dictionary).has("desire")).is_false()  # Desire's fight is not opened this run
	for id: String in (R61Sfx.data().get("events", {}) as Dictionary):
		assert_bool(id.contains("desire")).override_failure_message(id).is_false()
	assert_bool(R61Sfx.boss(&"all", &"boom", -8.0)).is_true()
	assert_float(float(R61Sfx.log.back()["tick"])).is_greater_equal(0.0)


func test_polish_yard_lift_and_hero_fall() -> void:
	_rows(false, true)
	assert_float(R61Sfx.r60_gain(&"lamp_lit")).is_equal(0.0)  # row OFF: Run 60 exactly
	assert_bool(R61Sfx.hero(&"death_fall")).is_false()
	_rows(true, true)
	for id: String in ["lamp_lit", "gate_open", "seren_blow", "class_pick_sword"]:
		assert_float(R61Sfx.r60_gain(StringName(id))).is_between(1.0, 4.0)
	assert_bool(R61Sfx.locked("level_up")).is_false()
	assert_bool(R61Sfx.locked("ichor_pickup")).is_true()  # never lifted or replaced
	assert_bool((R61Sfx.data().get("r60_gain", {}) as Dictionary).has("ichor_pickup")).is_false()
	R60Sfx.clock_override = 90000
	assert_bool(R61Sfx.hero(&"death_fall")).is_true()
	var before: int = R60Sfx.log.size()
	R60Sfx.clock_override = 91000
	assert_bool(R60Sfx.play(&"lamp_lit")).is_true()
	assert_float(float(R60Sfx.log[before]["db"])).is_greater(float((R60Sfx.event(&"lamp_lit")).get("db", 0.0)) + 2.0)


func test_play_waits_for_the_tree() -> void:
	# the lead (from O): a play while the host is still being added (a JUMP TO's first frame, tutorial58 _enter_room) waits for the tree: no
	# "Playback can only happen when a node is inside the scene tree" ERROR line
	F2Tunables.set_value(R60Scope.ROW_SFX, true)
	if R60Sfx.host != null and is_instance_valid(R60Sfx.host):
		R60Sfx.host.free()
	var h: Node = Node.new()
	R60Sfx.host = h
	R60Sfx._pool.clear()
	assert_bool(R60Sfx.play(&"ui_back")).is_true()
	assert_int(h.get_child_count()).is_equal(1)
	var p: AudioStreamPlayer = h.get_child(0) as AudioStreamPlayer
	assert_bool(p.is_inside_tree()).is_false()
	assert_bool(p.playing).is_false()
	assert_bool(p.tree_entered.is_connected(p.play)).is_true()
	get_tree().root.add_child(h)
	assert_bool(p.playing).is_true()
	assert_bool(p.tree_entered.is_connected(p.play)).is_false()  # one shot
	R60Sfx._pool.clear()


func test_death_screen_plays_game_over_once() -> void:
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	Music._r60m_ost_switch()
	var o: MusicOst = Music.ost
	assert_object(o).is_not_null()
	o.place_override = &"forest"
	o.step(0.2)
	Music.r61s_death_screen(true)
	assert_float(o.r61s_game_over_fade()).is_greater_equal(0.0)
	assert_bool(o.menu_open()).is_false()
	var n_go: int = o.moments.filter(func(m: String) -> bool: return m.begins_with("game_over")).size()
	Music.r61s_death_screen(true)  # twice: nothing new
	assert_int(o.moments.filter(func(m: String) -> bool: return m.begins_with("game_over")).size()).is_equal(n_go)
	for i: int in 30:
		o.step(0.1)
	assert_float(o.world_mult()).is_less(0.05)
	assert_float(o.r61s_game_over_fade()).is_greater(0.9)
	Music.r61s_death_screen(false)
	for i: int in 15:
		o.step(0.1)
	assert_float(o.r61s_game_over_fade()).is_less(0.0)  # faded and freed
	assert_float(o.world_mult()).is_greater(0.9)
	o.place_override = &""

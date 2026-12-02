extends GdUnitTestSuite
## Run 27 lane T: the story around BEGIN. The lines file (<= 25 lines, no word cap since Run 29 (reading time instead), every one DRAFT), the name (typed on the title's own
## sky, the default already in it, 12 letters at most, saved to Story.name_path: never GG's folder), the chain's steps (BEGIN -> stills ->
## home -> street -> card -> cliff -> the opening, steering only), the pick in the checkpoint (CONTINUE), and F2 STORY > R27 STORY OFF = Run 26.
## Scene changes go through the scene handlers: nothing is loaded for real.

const NAME_CFG: String = "user://tests/r27_t_story.cfg"
const OPENING: String = "res://rooms/finale/opening.tscn"

var _seen: Array[String] = []
var _t: ShowcaseTitle = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins STORY > R59 TALK KEY OFF (this suite presses Space / attack through lines and cards as in Run 58)
	F2Tunables.set_value(R59Scope.ROW_TALK_KEY, false)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys)
	GameState.reset()
	Story.headless_on = true
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROUTE, false)  # Run 28: this suite pins Run 27's BEGIN (R28 ROUTE OFF); tests/r28_o_route_test.gd the new one
	Story.reset_for_test()
	Story.name_path = NAME_CFG
	if FileAccess.file_exists(NAME_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NAME_CFG))
	Chain.chain_path = "user://tests/r27_t_story_chain.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Chain.chain_path))
	Chain.log.clear()
	_seen.clear()
	var h: Callable = func(p: String) -> void: _seen.append(p)
	Trials.scene_handler = h
	Showcase.scene_handler = h
	Chain.scene_handler = h
	Story.scene_handler = h
	_r62_pin_rows()  # Run 62 flip proof


func after_test() -> void:
	_r62_unpin_rows()  # Run 62 flip proof
	if is_instance_valid(_t):
		_t.free()
	_t = null
	Chain.leave()
	Chain.scene_handler = Callable()
	Chain.chain_path = "user://chain.cfg"
	Trials.scene_handler = Callable()
	Showcase.scene_handler = Callable()
	Story.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	Trials.active = false
	Trials.chain = false
	Story.reset_for_test()
	Story.headless_on = false
	Story.name_path = "user://story.cfg"
	var w: Node = get_tree().root.get_node_or_null(^"StoryWatch")
	if w != null:
		w.free()
	Loadout.reset_to_defaults()
	F2Tunables.end_test()


func test_the_lines_file_is_short_and_draft() -> void:
	StoryLines.reload()
	var ls: Dictionary = StoryLines.lines()
	var own: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(StoryLines.DATA)) as Dictionary).get("lines", {}) as Dictionary  # Run 31 S: the cap counts lines.json (lore.json and W's wasteland.json merge in)
	assert_int(own.size()).override_failure_message("at most 120 lines (Run 30: the 45 cap retired, the brief asks for a full first act)").is_less_equal(120)
	assert_int(ls.size()).is_greater(0)
	for k: Variant in ls.keys():
		var r: Dictionary = ls[k] as Dictionary
		# Run 29 (the review's 1.7): no word cap (it forced three-beat fragments); a reading-time rule instead: every line stays on
		# screen at least 3 s per 10 words (typing at 2 ticks a letter + the hold by its words)
		var line_text: String = str(r.get("text", ""))
		var words: int = line_text.split(" ", false).size()
		var on_screen_s: float = float(line_text.length()) * 2.0 / 60.0 + StoryLines.HOLD_BASE_S + StoryLines.HOLD_WORD_S * float(words)
		assert_float(on_screen_s).override_failure_message("%s: %d words on screen %.1f s (< 3 s per 10 words)" % [k, words, on_screen_s]).is_greater_equal(0.3 * float(words))
		assert_str(str(r.get("tag", ""))).override_failure_message("%s is not tagged DRAFT" % k).is_equal("DRAFT")
		assert_bool(["seren", "corvin", "desire", "card", "still", "look", "villager", "mono", "soldier"].has(str(r.get("who", "")))).is_true()
	for door: Variant in (StoryLines.data().get("trials_doors", {}) as Dictionary).values():
		assert_bool(ls.has(str(door))).override_failure_message("door line %s missing" % door).is_true()


func test_the_name_default_clean_saved_and_said() -> void:
	assert_str(Story.hero_name()).is_equal("Wren")
	Story.set_hero_name("Ada-Lovelace-Byron!!")
	assert_str(Story.hero_name()).override_failure_message("12 letters at most, nothing but name letters").is_equal("Ada-Lovelace")
	assert_bool(FileAccess.file_exists(NAME_CFG)).is_true()
	Story.reset_for_test()
	assert_str(Story.hero_name()).override_failure_message("read back from the file").is_equal("Ada-Lovelace")
	assert_str(StoryLines.text("bridge_2")).contains("Ada-Lovelace")
	assert_str(StoryLines.text("bridge_2")).not_contains("{name}")
	Story.set_hero_name("   ")
	assert_str(Story.hero_name()).override_failure_message("an empty name is the default").is_equal("Wren")


func test_the_title_name_card_types_and_accepts() -> void:
	_t = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	add_child(_t)
	var went: Array[int] = []
	_t.start_handler = func() -> void: went.append(1)
	_t.card_f = ShowcaseTitle.INTRO_F + 1
	_t.entry = _t.shown.find("BEGIN")
	assert_bool(_t.advance()).is_true()
	assert_str(String(_t.card)).override_failure_message("BEGIN with the story ON opens the name, not the controls").is_equal("name")
	assert_str(_t.name_text).is_equal("Wren")
	assert_bool(_t.name_pristine).is_true()
	_t.card_f = ShowcaseTitle.GUARD_F + 1
	for c: String in ["M", "i", "r", "a", "!"]:
		_t.type_name(c)
	assert_str(_t.name_text).override_failure_message("the first letter replaces the default; ! is not a name letter").is_equal("Mira")
	for i: int in 20:
		_t.type_name("x")
	assert_int(_t.name_text.length()).is_equal(12)
	assert_bool(_t.accept_name()).is_true()
	assert_array(went).is_equal([1])
	assert_str(Story.hero_name()).is_equal("Miraxxxxxxxx")


func test_begin_plays_the_story_then_the_fall() -> void:
	Showcase.start_chain(get_tree())
	assert_bool(Chain.active).is_true()
	assert_bool(Story.active).is_true()
	assert_array(_seen).is_equal([Story.SCENES[&"stills"]])
	Story.next(get_tree(), &"stills")
	assert_str(_seen.back()).is_equal(Story.SCENES[&"home"])
	Story.next(get_tree(), &"home")
	assert_str(_seen.back()).is_equal(Story.scene_path(&"street"))
	Story.pick(&"magic")  # what the spar's spar_done does before the ink
	assert_str(String(Loadout.weapon)).is_equal("arcanum")
	Story.next(get_tree(), &"street")
	assert_str(_seen.back()).is_equal(Story.SCENES[&"card"])
	Story.next(get_tree(), &"card")
	assert_str(_seen.back()).is_equal(Story.SCENES[&"cliff"])
	Story.next(get_tree(), &"cliff")
	assert_str(_seen.back()).is_equal(OPENING)
	assert_bool(Story.ran).override_failure_message("the fall knows the story ran: steering only").is_true()
	assert_bool(Story.active).is_false()
	assert_array(Story.log).contains(["begin", "stills", "home", "street", "pick:magic", "card", "cliff", "opening"])
	Chain.after_opening(get_tree())
	assert_bool(Story.ran).override_failure_message("cleared once the fall is over").is_false()


func test_the_name_and_the_pick_ride_the_checkpoint() -> void:
	Story.set_hero_name("Oriel")
	Showcase.start_chain(get_tree())
	Story.pick(&"bow")
	Chain.save_checkpoint({"step": "room", "room": 1, "room_id": "gallery"})
	var cp: Dictionary = Chain.load_checkpoint()
	assert_str(str(cp.get("name", ""))).is_equal("Oriel")
	assert_str(str(cp.get("class", ""))).is_equal("bow")
	Story.reset_for_test()
	Loadout.set_value("weapon", &"ferrum")
	Story.from_checkpoint(cp)
	assert_str(String(Story.picked)).is_equal("bow")
	assert_str(String(Loadout.weapon)).is_equal("sagitta")
	assert_str(Story.hero_name()).is_equal("Oriel")


func test_story_off_is_run_26() -> void:
	Story.register_f2()
	F2Tunables.set_value(Story.F2_ROW, false)
	Showcase.start_chain(get_tree())
	assert_array(_seen).is_equal([OPENING])
	assert_bool(Story.active).is_false()
	assert_bool(Story.ran).is_false()


func test_a_line_is_said_and_skipped() -> void:
	var who: Node2D = Node2D.new()
	add_child(who)
	who.global_position = Vector2(200.0, 300.0)
	StoryLines.said.clear()
	var l: StoryLines = StoryLines.say("spar_start", who)
	assert_object(l).is_not_null()
	assert_bool(StoryLines.busy()).is_true()
	assert_bool(l.desire).is_false()
	StoryLines.skip()
	assert_bool(StoryLines.busy()).is_false()
	assert_array(StoryLines.said).contains(["spar_start"])
	who.free()


func test_seren_in_both_endings() -> void:
	Showcase.start_chain(get_tree())  # BEGIN with the story ON: the chain is active
	for r: StringName in [&"killed", &"spared"]:
		var e: EndingShot = EndingShot.new()
		e.stage = Node2D.new()
		e.add_child(e.stage)
		add_child(e)
		e._build_seren()
		assert_object(e.seren).override_failure_message("Seren is in the %s ending" % r).is_not_null()
		for s: int in 420:
			if r == &"killed":
				e._seren_kill(6, s)
			else:
				e._seren_spare(4, s)
		assert_bool(e.seren.visible).is_true()
		var ys: Dictionary = {}
		for s2: int in 120:
			if r == &"killed":
				e._seren_kill(7, s2)
			else:
				e._seren_spare(5, s2)
			ys[e.seren.position.y] = true
		assert_int(ys.size()).override_failure_message("her held drawing breathes (1 px), never a freeze").is_equal(2)
		if r == &"killed":
			assert_array(e.seren_marks).contains(["in", "stop", "step_back", "line"])
		else:
			assert_array(e.seren_marks).contains(["in", "stop", "sit", "line"])
		StoryLines.skip()
		e.free()
	Chain.leave()
	var off: EndingShot = EndingShot.new()
	off.stage = Node2D.new()
	off.add_child(off.stage)
	off._build_seren()
	assert_object(off.seren).override_failure_message("THE HALL (no chain): no Seren").is_null()
	off.free()


func test_the_stills_come_from_data_and_their_switch() -> void:
	assert_array(StoryStills.ids()).override_failure_message("the judge kept the world still only").is_equal(["world"])
	assert_array(StoryStills.lines_of("world")).override_failure_message("the world carries the Ichor line").is_equal(["still_world", "still_ichor"])
	Story.register_f2()
	F2Tunables.set_value(Story.F2_STILLS, false)
	Showcase.start_chain(get_tree())
	assert_array(_seen).override_failure_message("STILLS OFF: the name goes straight to home").is_equal([Story.SCENES[&"home"]])
	assert_bool(StoryLines.lines().has("still_ichor")).override_failure_message("a cut still's line stays in the file").is_true()


func test_the_ignite_is_the_lullabys_first_big_hit() -> void:
	Music.cue_log.clear()
	Story.awaken_mark(&"hush")
	Story.awaken_mark(&"ignite")
	assert_array(Music.cue_log).contains([&"awaken_hush", &"awaken_ignite"])
	assert_bool(Story.awake).is_true()
	var c: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/music/cues.json")) as Dictionary)["cues"] as Dictionary
	assert_str(str((c["awaken_ignite"] as Dictionary).get("play", ""))).override_failure_message("A's first beat: the Lullaby's first big hit").is_equal("a")
	assert_bool(bool((c["awaken_hush"] as Dictionary).get("cut", false))).is_true()
	Music.conductor_stop()


# Run 62 flip proof (the lead's helper, docs/goal62/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R62_PINNED: Array[StringName] = [&"r62_no_dialogue"]
var _r62_saved: Dictionary = {}


func _r62_pin_rows() -> void:
	for id: StringName in _R62_PINNED:
		if not _r62_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r62_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r62_unpin_rows() -> void:
	for id: StringName in _r62_saved:
		var v: Variant = _r62_saved[id]
		F2Tunables.set_value(id, v if v != null else _r62_default(id))
	_r62_saved.clear()


func _r62_default(id: StringName) -> bool:
	match id:
		&"r62_no_dialogue": return F2Tunables.R62_NO_DIALOGUE_DEFAULT
		&"r62_titles": return F2Tunables.R62_TITLES_DEFAULT
		&"r62_map": return F2Tunables.R62_MAP_DEFAULT
		&"r62_concise": return F2Tunables.R62_CONCISE_DEFAULT
		&"r62_boss_ends": return F2Tunables.R62_BOSS_ENDS_DEFAULT
		&"r62_dash_key": return F2Tunables.R62_DASH_KEY_DEFAULT
		&"r62_sling": return F2Tunables.R62_SLING_DEFAULT
	return false

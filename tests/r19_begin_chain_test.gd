extends GdUnitTestSuite
## Run 19 lane C: the BEGIN chain. The title's entries (BEGIN first and the default, OPENING), Esc > CHEATS > FINALE RUN, the finale's music
## by stage (BeginRun -> the conductor: the Hall's A then B under half health, the breakdown and the window's cut, the Cloister's rebuild/climax,
## the Fall, the choice's cut, the spare's outro), and the end of a BEGIN run going back to the title after the end card.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _t: ShowcaseTitle
var _went: Array[String] = []
var _chain0: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	R59Scope.register_f2()  # R59F: Run 59 F pins UI > R59 TITLE OFF (Run 58's title entries and dev keys F1 / F2 / F3 / F9 / H)
	F2Tunables.set_value(R59Scope.ROW_TITLE, false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	Music.reset_for_test()
	Music.load_maps()
	Music.sound_log.clear()
	Showcase.stop()
	Showcase.begin_run = false
	_went.clear()
	Showcase.scene_handler = func(path: String) -> void: _went.append(path)
	_chain0 = Chain.chain_path
	Chain.chain_path = "user://tests/r19_no_chain.cfg"  # Run 24: no CONTINUE on the title here (a temp path that never exists)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	if is_instance_valid(_t):
		_t.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	Showcase.scene_handler = Callable()
	Showcase.begin_run = false
	Showcase.stop()
	Music.reset_for_test()
	HeroHud.enabled = true
	GameState.reset()
	Chain.chain_path = _chain0
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _press(action: StringName) -> void:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = true
	_t._unhandled_input(e)


func test_title_begin_is_the_default_and_opening_is_below_it() -> void:
	_t = (load(Showcase.TITLE_SCENE) as PackedScene).instantiate() as ShowcaseTitle
	var calls: Array[int] = []
	_t.start_handler = func() -> void: calls.append(1)
	add_child(_t)
	await _wait(2)
	assert_array(ShowcaseTitle.ENTRIES).is_equal(["BEGIN", "THE HALL", "OPENING", "TRIALS"])  # Run 22: TRIALS; Run 24 (R24-L1): THE HALL (the old BEGIN)
	_t.card_f = ShowcaseTitle.INTRO_F
	assert_int(_t.entry).is_equal(0)
	_press(&"move_down")
	assert_int(_t.entry).is_equal(1)
	_press(&"move_down")
	assert_int(_t.entry).is_equal(2)  # Run 24: OPENING is the third entry (THE HALL second)
	_press(&"move_down")
	assert_int(_t.entry).is_equal(3)  # TRIALS
	_press(&"move_down")
	if _t.shown.has("WASTELAND"):  # Run 31 W: WASTELAND under TRIALS (F2 WORLD > R31 WASTELAND ON TITLE)
		assert_int(_t.entry).is_equal(4)
		_press(&"move_down")
	assert_int(_t.entry).is_equal(0)  # it wraps
	_press(&"move_up")
	if _t.shown.has("WASTELAND"):  # Run 31 W: wraps to WASTELAND first
		assert_int(_t.entry).is_equal(4)
		_press(&"move_up")
	assert_int(_t.entry).is_equal(3)
	_press(&"move_up")
	assert_int(_t.entry).is_equal(2)
	assert_str(String(_t.card)).is_equal("title")  # choosing does not leave the card
	assert_bool(_t.advance()).is_true()
	assert_str(_t.chosen).is_equal("OPENING")
	assert_int(ShowcaseTitle.ENTRY_Y + 4 * ShowcaseTitle.ENTRY_GAP).is_less(290)  # Run 24: five entries (with CONTINUE), the last clear of PRESS ANY KEY (y 300)
	assert_int(_t.entry_at(Vector2(320.0, float(ShowcaseTitle.ENTRY_Y)))).is_equal(0)
	assert_int(_t.entry_at(Vector2(320.0, float(ShowcaseTitle.ENTRY_Y + ShowcaseTitle.ENTRY_GAP)))).is_equal(1)
	assert_int(_t.entry_at(Vector2(40.0, float(ShowcaseTitle.ENTRY_Y)))).is_equal(-1)


func test_begin_starts_the_finale_from_the_entrance_and_ending_done_goes_back_to_the_title() -> void:
	Showcase.begin(get_tree())
	assert_bool(Showcase.begin_run).is_true()
	assert_array(_went).is_equal(["res://rooms/finale/finale.tscn"])
	assert_int(FinaleRoom.start_checkpoint).is_equal(1)
	assert_bool(FinaleRoom.skip_beats).is_false()  # the entrance cutscene plays
	var before: int = Showcase.runs_finished
	Showcase.ending_done(get_tree(), &"spared")
	assert_bool(Showcase.begin_run).is_false()
	assert_int(Showcase.runs_finished).is_equal(before + 1)
	assert_str(String(Showcase.last_result)).is_equal("spared")
	assert_str(_went.back()).is_equal(Showcase.TITLE_SCENE)
	Showcase.ending_done(get_tree(), &"killed")  # not in a run: nothing
	assert_int(Showcase.runs_finished).is_equal(before + 1)


func test_the_cheats_page_has_finale_run_after_the_old_rows() -> void:
	var idx: int = -1
	var dmg: int = -1
	for i: int in CheatsPage.ROWS.size():
		var r: Dictionary = CheatsPage.ROWS[i]
		if r["id"] == &"finale_run":
			idx = i
			assert_str(String(r["label"])).is_equal("FINALE RUN")
		elif r["id"] == &"damage_x":
			dmg = i
	assert_int(idx).override_failure_message("no FINALE RUN row").is_greater(dmg)  # after DAMAGE x: the rows above keep their places


func _open_room(cp: int) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	await _wait(4)


func _section_after(frames: int) -> StringName:
	for i: int in frames:
		await get_tree().physics_frame
	return Music.current_section()


func test_the_finale_plays_desires_theme_by_stage() -> void:
	F2Tunables.set_value(Music.R21_ROW, false)  # Run 21 C: pins Run 20's near-silent cut (R21 MUSIC UNDER EVERY CUTSCENE OFF); RETIRE_LIST
	await _open_room(1)
	var br: BeginRun = _room.get_node(^"BeginRun") as BeginRun
	assert_object(br).is_not_null()
	assert_bool(Music.conductor_playing()).is_true()
	assert_str(String(await _section_after(30))).is_equal("p1_early")
	assert_str(String(Music.section_info(&"p1_early")["song"])).is_equal("desire_map")
	# Desire under two thirds of its health: phase 1's later stages
	_room.desire.health.hp = int(float(_room.desire.health.max_hp) * 0.5)
	assert_str(String(await _section_after(40))).is_equal("p1_late")
	# the transformation; the window breaking: near-silence on the next downbeat
	_room.call(&"_set_stage", &"t1")
	assert_str(String(await _section_after(40))).is_equal("transform")
	_room.breached = true
	await _wait(60)
	assert_array(br.want_log).contains(["cut:breach"])
	assert_float(Music.conductor_level()).is_less(0.1)
	# it crashes out: phase 2 slams in on a downbeat (the music comes back)
	_room.call(&"_set_stage", &"ledge")
	assert_str(String(await _section_after(110))).is_equal("p2")
	assert_array(br.want_log).contains(["slam"])
	assert_float(Music.conductor_level()).is_greater(0.5)
	# the edge (out of order), the Fall, the ride, the choice
	_room.call(&"_set_stage", &"t2")
	# Run 20 C (R2, the chase): phase 2's music rides on to the leap ("edgep2"), the quiet edge after it; OFF = Run 19's "edge"
	assert_array(["edge", "edgep2", "p2"]).contains([String(await _section_after(40))])
	_room.call(&"_set_stage", &"fall")
	assert_str(String(await _section_after(40))).is_equal("p3")
	_room.call(&"_set_stage", &"freeze")
	assert_str(String(await _section_after(40))).is_equal("ride")
	_room.call(&"_set_stage", &"choose")
	assert_str(String(await _section_after(40))).is_equal("choice")
	# the spare: the Lullaby's outro (the motif resolves)
	_room.result = &"spared"
	_room.call(&"_set_stage", &"ending")
	assert_str(String(await _section_after(40))).is_equal("outro")
	assert_str(String(Music.section_info(&"outro")["song"])).is_equal("finale_map")


func test_the_kill_lands_on_the_impact_then_the_music_box() -> void:
	await _open_room(3)
	_room.call(&"_set_stage", &"choose")
	await _wait(30)
	_room.result = &"killed"
	_room.call(&"_set_stage", &"ending")
	assert_str(String(await _section_after(40))).is_equal("impact")
	var to_hit: float = Music.seconds_to_hit()
	assert_float(to_hit).is_between(0.0, 1.0)  # the blade has under a second to land on the hit
	var br: BeginRun = _room.get_node(^"BeginRun") as BeginRun
	Music.conductor_stop()  # (the fade has played out)
	await _wait(5)
	assert_array(br.want_log).contains(["final_impact", "kill_break"])
	assert_array(Music.sound_log).contains(["cue_motif_fragment_broken.wav"])
	await _wait(BeginRun.KILL_DRONE_AFTER_F + 5)
	assert_array(br.want_log).contains(["drone+rain"])
	assert_array(Music.sound_log).contains(["cue_drone_low.wav", "cue_rain_loop.wav"])


func test_the_opening_plays_the_lullaby_and_the_catch_lands_on_its_big_hit() -> void:
	var host: Node2D = Node2D.new()
	host.set(&"name", "OpeningHost")
	var stage_holder: Dictionary = {"stage": &"open"}
	add_child(host)
	var fake: _FakeOpening = _FakeOpening.new()
	host.add_child(fake)
	var om: OpeningMusic = OpeningMusic.attach(fake)
	await _wait(5)
	assert_str(String(Music.current_section())).is_equal("intro")
	fake.stage = &"between"
	await _wait(60)
	assert_array(om.log).contains(["hand_close"])
	fake.stage = &"catch"
	await _wait(40)
	assert_array(om.log).contains(["hand_catch"])
	assert_str(String(Music.current_section())).is_equal("a")
	# the title's OPENING: 8 s after its end card, back to the title
	Showcase.opening_run = true
	fake.stage = &"over"
	await _wait(OpeningMusic.BACK_TO_TITLE_F + 3)
	assert_array(om.log).contains(["title"])
	assert_str(_went.back()).is_equal(Showcase.TITLE_SCENE)
	assert_bool(Showcase.opening_run).is_false()
	host.queue_free()
	assert_bool(stage_holder.is_empty()).is_false()


class _FakeOpening:
	extends Node
	var stage: StringName = &"open"


func test_the_old_beats_cut_then_calm_brings_the_music_back() -> void:
	F2Tunables.set_value(Music.R21_ROW, false)  # Run 21 C: pins Run 20's near-silent cut (R21 MUSIC UNDER EVERY CUTSCENE OFF); RETIRE_LIST
	Music.virtual_clock = true
	Music.play_section(&"p1_early")
	Music.cue(&"cut")
	for i: int in 120:
		Music.conductor_step(1.0 / 60.0)
	assert_float(Music.conductor_level()).is_less(0.1)
	Music.cue(&"p1_calm")
	for i: int in 6:
		Music.conductor_step(1.0 / 60.0)
	assert_float(Music.conductor_level()).is_greater(0.9)
	Music.virtual_clock = false


func test_the_cue_book_names_every_moment() -> void:
	var names: Array = Music.cue_names()
	for n: String in ["motif_full", "motif_fragment", "motif_resolve", "hand_close", "hand_catch", "desire_reveal", "window_break",
			"transform_slam", "final_impact", "kill_break", "drone", "rain", "choice_hold"]:
		assert_bool(names.has(n)).override_failure_message("missing cue " + n).is_true()
	for f: String in ["cue_motif_fragment_broken.wav", "cue_drone_low.wav", "cue_rain_loop.wav"]:
		assert_bool(ResourceLoader.exists("res://audio/mus/" + f)).override_failure_message("missing " + f).is_true()


func test_a_begin_run_goes_back_to_the_title_after_the_end_card() -> void:
	await _open_room(3)
	F2Tunables.set_value(&"r19_end_card_s", 3.0)
	Showcase.begin_run = true
	var before: int = Showcase.runs_finished
	_room.result = &"killed"
	_room.call(&"_set_stage", &"over")
	await _wait(170)
	assert_int(Showcase.runs_finished).is_equal(before)
	await _wait(20)
	assert_int(Showcase.runs_finished).is_equal(before + 1)
	assert_str(_went.back()).is_equal(Showcase.TITLE_SCENE)
	assert_str(String(Showcase.last_result)).is_equal("killed")

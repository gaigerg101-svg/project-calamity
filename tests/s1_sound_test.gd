extends GdUnitTestSuite
## Night 02 S1: the night's features are audible. Headless runs use the Dummy audio driver, so these tests check the WIRING: which cue and which
## file is asked for on each event (SoundCues.log, MoveRunner.sfx_requests, Music.track_log), the music state machine (Golem arena -> plea
## drop -> kill / spare, Desire arena -> time stop duck -> release -> withdraw, leaving the room), the F2 SOUND rows, and that nothing errors.
## Nobody listened: the files and the mix are not judged here.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const GOLEM_SCENE: String = "res://rooms/boss/worm_arena.tscn"  # Run 28 B: the Golem arena is gone (GG 16 Nov); the worm plays the same boss-fight cue
const LAB_SCENE: String = "res://rooms/test/movement_lab.tscn"

var _lab: Node
var _hero: Hero


## The audio thread lets go of a stopped sound a moment later: wait for it so the run does not end with sounds in flight.
func after() -> void:
	MoveRunner.stop_all_sfx()
	Music.stop_now()
	await get_tree().create_timer(0.5).timeout


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false
	Music.reset_for_test()
	SoundCues.log.clear()
	MoveRunner.sfx_requests.clear()
	_r60_pin_rows()  # Run 60 flip proof


func after_test() -> void:
	_r60_unpin_rows()  # Run 60 flip proof
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroCombat.showcase_only = true
	HeroHud.enabled = true
	Music.reset_for_test()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Runs the music fades for `seconds` in 1/60 s steps.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		Music.step(1.0 / 60.0)


func _requested(stem: StringName) -> bool:
	return MoveRunner.sfx_requests.has(stem)


# ------------------------------------------------------------------ the files
func test_every_file_a_cue_or_a_track_names_exists_in_the_repo() -> void:
	for id_var: Variant in SoundCues.EVENTS.keys():
		var id: StringName = id_var
		assert_bool(SoundCues.layers_for(id).is_empty()).override_failure_message("%s has no layers" % id).is_false()
		for layer_var: Variant in SoundCues.layers_for(id):
			var layer: Dictionary = layer_var
			var path: String = MoveRunner.sfx_path(layer["id"])
			assert_str(path).override_failure_message("%s: no file for %s" % [id, layer["id"]]).is_not_empty()
			assert_bool(ResourceLoader.exists(path)).is_true()
			assert_bool(path.begins_with("res://audio/")).is_true()  # only audio already in the repo
	for t: Dictionary in Music.TRACKS:
		assert_bool(ResourceLoader.exists(Music.track_path(t["id"]))).override_failure_message(String(t["id"])).is_true()
	assert_str(Music.track_path(&"nope")).is_empty()


func test_the_stingers_folder_is_found_by_the_sound_index() -> void:
	assert_str(MoveRunner.sfx_path(&"impactGlass_heavy_001")).is_equal("res://audio/stingers/impactGlass_heavy_001.ogg")
	assert_str(MoveRunner.sfx_path(&"bell_toll")).is_equal("res://audio/sfx/kenney/bell_toll.ogg")
	assert_str(MoveRunner.sfx_path(&"sfx_block_chip_01")).is_equal("res://audio/sfx/combat/sfx_block_chip_01.wav")


# ------------------------------------------------------------------ F2
func test_the_sound_tab_has_a_row_for_every_volume_and_switch() -> void:
	Music.register_f2()
	SoundCues.register_f2()
	assert_array(F2Tunables.tab_names()).contains(["SOUND"])
	for id: StringName in [&"mus_level", &"mus_fade_s", &"mus_plea_pct", &"mus_stop_pct", &"mus_golem_track", &"mus_desire_track"]:
		assert_bool(F2Tunables.has(id)).override_failure_message(String(id)).is_true()
	for id_var: Variant in SoundCues.EVENTS.keys():
		var def: Dictionary = SoundCues.EVENTS[id_var]
		assert_bool(F2Tunables.has(def["row"])).override_failure_message(String(def["row"])).is_true()
	assert_int(F2Tunables.rows("SOUND").size()).is_between(10, 24)  # Run 05 B4 adds the frame-event rows


func test_a_cue_at_zero_percent_is_logged_but_plays_nothing() -> void:
	Music.register_f2()
	SoundCues.register_f2()
	F2Tunables.set_value(&"snd_card", 0.0)
	SoundCues.play(get_tree(), &"name_card")
	assert_array(SoundCues.log).is_equal([&"name_card"])
	assert_array(MoveRunner.sfx_requests).is_empty()
	F2Tunables.set_value(&"snd_card", 60.0)
	SoundCues.play(get_tree(), &"name_card")
	assert_array(MoveRunner.sfx_requests).is_equal([&"impactPlate_heavy_004"])


func test_a_recorded_gold_sting_dropped_into_audio_sfx_replaces_the_stand_in() -> void:
	# nobody dropped one in yet: the stand-in plays. (The stems the real file would have are HeroCombat.PARRY_SFX.)
	assert_bool(SoundCues.replaced(&"parry_gold")).is_false()
	for stem: StringName in (SoundCues.EVENTS[&"parry_gold"] as Dictionary)["unless"]:
		assert_bool(HeroCombat.PARRY_SFX.has(stem)).is_true()


# ------------------------------------------------------------------ the events in the real game
func _lab_with(weapon: StringName) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_lab.call("apply_tape", {"walker": false})
	_hero.position = Vector2(900.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	F2Tunables.set_value(&"mana_regen", 0.0)
	await _wait(8)
	SoundCues.log.clear()
	MoveRunner.sfx_requests.clear()


func _blow() -> HitInfo:
	var info: HitInfo = HitInfo.new()
	info.damage = 2
	info.kind = &"gold"
	info.parryable = true
	info.source_pos = _hero.global_position + Vector2(30.0, 0.0)
	info.contact = _hero.global_position + Vector2(10.0, -26.0)
	info.knockback = Vector2(-160.0, -120.0)
	return info


func _guard_to(f: int) -> void:
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	var n: int = 0
	while _hero.combat.runner.frame < f and n < 60:
		await _wait(1)
		n += 1


func test_a_perfect_parry_asks_for_the_clink_the_crack_and_the_glass_sting() -> void:
	await _lab_with(&"ferrum")
	await _guard_to(1)
	assert_str(String(_hero.combat.guard_window())).is_equal("perfect")
	assert_bool(_hero.combat.hurtbox.receive(_blow())).is_true()
	assert_int(_hero.combat.perfect_parries).is_equal(1)
	assert_array(SoundCues.log).is_equal([&"parry_gold", &"parry"])  # Run 09 C5: the parry cue now plays the picked "parry" event (data/sfx_map.json)
	assert_bool(_requested(&"sfx_block_chip_01")).is_true()  # the move's own clink
	assert_bool(MoveRunner.sfx_requests.any(func(r: StringName) -> bool: return String(r).begins_with("r9_parry_"))).is_true()


func test_a_late_parry_is_the_block_chip_and_no_gold_sting() -> void:
	await _lab_with(&"ferrum")
	await _guard_to(14)  # Run 10 B: the perfect window is 10 ticks now (was 6), the late window runs to 22
	assert_str(String(_hero.combat.guard_window())).is_equal("late")
	assert_bool(_hero.combat.hurtbox.receive(_blow())).is_true()
	assert_int(_hero.combat.late_parries).is_equal(1)
	assert_array(SoundCues.log).contains_exactly([&"parry_late", &"hero_hurt"])  # the half that gets through also hurts
	assert_bool(SoundCues.log.has(&"parry_gold")).is_false()
	assert_array(MoveRunner.sfx_requests).contains_exactly([&"sfx_block_chip_01", &"sfx_player_hurt_01"])


func test_each_school_special_asks_for_its_own_cast_cue() -> void:
	var swing: Dictionary = {&"umbra": &"sfx_swing_heavy_01", &"arcanum": &"sfx_swing_heavy_01", &"sagitta": &"sfx_swing_heavy_02", &"ferrum": &"sfx_swing_heavy_02"}
	for school: StringName in [&"umbra", &"arcanum", &"sagitta", &"ferrum"]:
		await _lab_with(school)
		_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 0.0)
		await _wait(3)
		Input.action_press(&"attack_b")
		await _wait(2)
		Input.action_release(&"attack_b")
		assert_int(_hero.combat.specials).override_failure_message("%s special did not start" % school).is_equal(1)
		assert_bool(SoundCues.log.has(StringName("special_" + String(school)))).override_failure_message(String(school)).is_true()
		assert_bool(_requested(swing[school])).override_failure_message(String(school)).is_true()
		Input.action_release(&"attack_b")
		_lab.queue_free()
		await _wait(2)
		Projectile.clear_pool()


func test_the_hero_taking_damage_asks_for_the_hurt_thud() -> void:
	Events.hero_hurt.emit(Vector2(10.0, 20.0), 1)
	assert_array(SoundCues.log).is_equal([&"hero_hurt"])
	assert_array(MoveRunner.sfx_requests).is_equal([&"sfx_player_hurt_01"])


func test_every_school_has_a_special_cue() -> void:
	for school: StringName in [&"ferrum", &"arcanum", &"sagitta", &"umbra"]:
		assert_bool(SoundCues.has_event(StringName("special_" + String(school)))).override_failure_message(String(school)).is_true()


func test_the_boss_name_card_asks_for_its_stinger_once() -> void:
	F2Tunables.set_value(BossBar.ROW_ONE_TITLE, false)  # Run 31 lead (gate): R29 ONE TITLE (ON) has no plate card, so no stinger; this case pins the card's OFF side
	var boss: StubBoss = StubBoss.new()
	add_child(boss)
	var bar: BossBar = BossBar.new()
	bar.boss = boss
	add_child(bar)
	for i: int in 3:
		bar._physics_process(0.0)
	assert_array(SoundCues.log).is_empty()  # not before the fight starts
	boss.started = true
	for i: int in 100:
		bar._physics_process(0.0)
	assert_array(SoundCues.log).is_equal([&"name_card"])
	assert_array(MoveRunner.sfx_requests).is_equal([&"impactPlate_heavy_004"])
	bar.queue_free()
	boss.queue_free()


class StubBoss extends Node:
	var started: bool = false
	var state: StringName = &"idle"
	var health: Health = null


func test_no_name_card_means_no_stinger() -> void:
	F2Tunables.set_value(&"boss_card_s", 0.0)
	var boss: StubBoss = StubBoss.new()
	boss.started = true
	add_child(boss)
	var bar: BossBar = BossBar.new()
	bar.boss = boss
	add_child(bar)
	for i: int in 10:
		bar._physics_process(0.0)
	assert_array(SoundCues.log).is_empty()
	bar.queue_free()
	boss.queue_free()


# ------------------------------------------------------------------ the music
func test_the_golem_track_fades_in_drops_at_the_plea_and_returns_on_the_kill_with_the_bell() -> void:
	Music.notice_scene(GOLEM_SCENE, 101)
	assert_array(Music.track_log).is_empty()  # the room itself is quiet
	GameState.music_cue.emit(&"golem_fight")
	_run(0.1)
	assert_array(Music.track_log).is_equal([&"celesta"])
	assert_array(Music.stream_paths).is_equal(["res://audio/mus/mus_celesta_in_the_snow.mp3"])
	assert_float(Music.volume_linear()).is_less(0.5)  # fading in, not at once
	_run(1.5)
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)  # MUSIC LEVEL 50 %
	GameState.music_cue.emit(&"drop")
	_run(1.5)
	assert_float(Music.volume_linear()).is_equal_approx(0.5 * 0.15, 0.001)  # PLEA DROP 15 %
	assert_bool(Music.state()["plea"]).is_true()
	assert_array(Music.track_log).is_equal([&"celesta"])  # the same track, only lower
	GameState.music_cue.emit(&"killed")
	assert_bool(_requested(&"bell_toll")).is_true()
	assert_array(SoundCues.log).is_equal([&"plea_toll"])
	_run(1.5)
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)  # back


func test_the_spare_brings_the_music_back_without_the_bell() -> void:
	Music.notice_scene(GOLEM_SCENE, 102)
	GameState.music_cue.emit(&"golem_fight")
	_run(2.0)
	GameState.music_cue.emit(&"drop")
	_run(2.0)
	GameState.music_cue.emit(&"spared")
	_run(2.0)
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)
	assert_bool(_requested(&"bell_toll")).is_false()


func test_desire_has_another_track_and_the_time_stop_ducks_it_and_gives_it_back() -> void:
	Music.notice_scene("res://rooms/boss/desire_arena.tscn", 103)
	GameState.music_cue.emit(&"desire_fight")
	_run(2.0)
	assert_array(Music.track_log).is_equal([&"tick_tock"])
	assert_str(Music.stream_paths[0]).is_equal("res://audio/mus/mus_tick_tock_waltz.mp3")
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)
	Events.time_stop.emit(true)
	assert_bool(_requested(&"impactBell_heavy_001")).is_true()  # the start stinger
	_run(0.5)
	assert_float(Music.volume_linear()).is_equal_approx(0.5 * 0.2, 0.001)  # ducked to 20 % within half a second
	MoveRunner.sfx_requests.clear()
	Events.time_stop.emit(false)
	assert_bool(_requested(&"impactGlass_heavy_001")).is_true()  # the release stinger
	_run(0.5)
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)
	assert_array(SoundCues.log).is_equal([&"stop_start", &"stop_end"])
	GameState.music_cue.emit(&"desire_withdraw")
	_run(1.5)
	assert_float(Music.volume_linear()).is_equal(0.0)
	assert_str(String(Music.state()["cur"])).is_empty()


func test_a_new_fight_waits_for_the_old_track_to_fade_out() -> void:
	Music.notice_scene(GOLEM_SCENE, 104)
	GameState.music_cue.emit(&"golem_fight")
	_run(2.0)
	GameState.music_cue.emit(&"desire_fight")
	_run(0.3)
	assert_array(Music.track_log).is_equal([&"celesta"])  # still fading the old one out
	assert_float(Music.volume_linear()).is_less(0.5)
	_run(2.0)
	assert_array(Music.track_log).is_equal([&"celesta", &"tick_tock"])
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)


func test_the_same_track_asked_again_does_not_restart() -> void:
	Music.notice_scene(GOLEM_SCENE, 105)
	GameState.music_cue.emit(&"golem_fight")
	_run(2.0)
	GameState.music_cue.emit(&"golem_fight")  # the fight starts again after a death
	_run(2.0)
	assert_array(Music.track_log).is_equal([&"celesta"])
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)


func test_a_reloaded_arena_keeps_the_track_and_clears_the_ducks_a_door_to_the_lab_fades_it_out() -> void:
	Music.notice_scene(GOLEM_SCENE, 106)
	GameState.music_cue.emit(&"golem_fight")
	_run(2.0)
	GameState.music_cue.emit(&"drop")
	Events.time_stop.emit(true)
	assert_bool(Music.state()["plea"]).is_true()
	Music.notice_scene(GOLEM_SCENE, 107)  # the hero died and the same scene file loaded again
	assert_bool(Music.state()["plea"]).is_false()
	assert_bool(Music.state()["stop"]).is_false()
	_run(2.0)
	assert_float(Music.volume_linear()).is_equal_approx(0.5, 0.001)
	assert_array(Music.track_log).is_equal([&"celesta"])
	Music.notice_scene(LAB_SCENE, 108)  # through the door: no cue in the lab, so it is quiet
	_run(2.0)
	assert_float(Music.volume_linear()).is_equal(0.0)
	assert_str(String(Music.state()["cur"])).is_empty()
	Music.notice_scene("", 0)  # a scene change in flight is ignored
	assert_str(String(Music.state()["cur"])).is_empty()


func test_the_f2_rows_choose_the_track_the_level_and_the_drops() -> void:
	Music.register_f2()
	F2Tunables.set_value(&"mus_golem_track", 3.0)
	F2Tunables.set_value(&"mus_level", 100.0)
	F2Tunables.set_value(&"mus_plea_pct", 0.0)
	Music.notice_scene(GOLEM_SCENE, 109)
	GameState.music_cue.emit(&"golem_fight")
	_run(2.0)
	assert_array(Music.track_log).is_equal([&"untitled"])
	assert_float(Music.volume_linear()).is_equal_approx(1.0, 0.001)
	GameState.music_cue.emit(&"drop")
	_run(1.5)
	assert_float(Music.volume_linear()).is_equal(0.0)


func test_the_boss_cues_really_start_the_music_from_the_golem_and_from_desire() -> void:
	# the real bosses announce the cues the Music listens to
	var src_g: String = FileAccess.get_file_as_string("res://game/bosses/worm/veinwyrm.gd")  # Run 28 B: was the Golem (gone)
	var src_d: String = FileAccess.get_file_as_string("res://game/bosses/desire.gd")
	for cue: String in ["golem_fight", "drop", "killed", "spared"]:
		assert_bool(src_g.contains("music_cue.emit(&\"%s\")" % cue)).override_failure_message(cue).is_true()
	for cue: String in ["desire_fight", "desire_withdraw"]:
		assert_bool(src_d.contains("music_cue.emit(&\"%s\")" % cue)).override_failure_message(cue).is_true()
	assert_bool(src_d.contains("Events.time_stop.emit(true)")).is_true()
	assert_bool(src_d.contains("Events.time_stop.emit(false)")).is_true()


# ------------------------------------------------------------------ audio really playing / audio off
func test_nothing_errors_with_the_audio_driver_off_and_with_the_stream_really_playing() -> void:
	# audio off (the headless default): the state machine runs, no stream is loaded
	Music.notice_scene(GOLEM_SCENE, 110)
	GameState.music_cue.emit(&"golem_fight")
	_run(1.0)
	assert_object(Music.player().stream).is_null()
	assert_bool(Music.player().playing).is_false()
	Music.stop_now()
	# the stream really loaded and started (the Dummy driver mixes it to nothing); the mp3 loops
	Music.reset_for_test()
	Music.play_in_headless = true
	Music.notice_scene(GOLEM_SCENE, 111)
	GameState.music_cue.emit(&"golem_fight")
	_run(0.2)
	assert_object(Music.player().stream).is_not_null()
	assert_bool(Music.player().stream is AudioStreamMP3).is_true()
	assert_bool((Music.player().stream as AudioStreamMP3).loop).is_true()
	assert_bool(Music.player().playing).is_true()
	assert_bool(String(Music.player().bus) in ["Music", "Master"]).is_true()  # Master until GameSettings has made the Music bus
	Events.time_stop.emit(true)  # the stingers go through the real pooled players
	Events.time_stop.emit(false)
	SoundCues.play(get_tree(), &"parry_gold")
	await _wait(2)
	Music.stop_now()
	assert_object(Music.player().stream).is_null()
	assert_bool(Music.player().playing).is_false()


# Run 60 flip proof (the lead's helper, docs/goal60/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R60_PINNED: Array[StringName] = [&"r60_music"]
var _r60_saved: Dictionary = {}


func _r60_pin_rows() -> void:
	for id: StringName in _R60_PINNED:
		_r60_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r60_unpin_rows() -> void:
	for id: StringName in _r60_saved:
		var v: Variant = _r60_saved[id]
		F2Tunables.set_value(id, v if v != null else _r60_default(id))
	_r60_saved.clear()


func _r60_default(id: StringName) -> bool:
	match id:
		&"r60_opening": return F2Tunables.R60_OPENING_DEFAULT
		&"r60_frame": return F2Tunables.R60_FRAME_DEFAULT
		&"r60_checkpoints": return F2Tunables.R60_CHECKPOINTS_DEFAULT
		&"r60_upgrades": return F2Tunables.R60_UPGRADES_DEFAULT
		&"r60_sfx": return F2Tunables.R60_SFX_DEFAULT
		&"r60_music": return F2Tunables.R60_MUSIC_DEFAULT
		&"r59_final_boss": return F2Tunables.R59_FINAL_BOSS_DEFAULT
	return false

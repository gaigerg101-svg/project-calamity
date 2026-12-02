extends GdUnitTestSuite
## Run 16 lane A: the human-like bot (tools/bots/human_bot.gd). It reads a move only from Events.boss_move_started, after its reaction time;
## it logs per-move hits, phase lengths and the result.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _bot: HumanBot


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	_r63_pin_rows()  # Run 63 flip proof


func after_test() -> void:
	_r63_unpin_rows()  # Run 63 flip proof
	if is_instance_valid(_bot):
		_bot.release_all()
		_bot.queue_free()
	for a: StringName in HumanBot.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_bot = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _start(style: StringName, knows: bool) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_bot = HumanBot.new()
	get_tree().root.add_child(_bot)
	_bot.setup(_room.hero, _room.desire, _room, style, 4, knows)
	await _wait(3)


## 220-300 ms is 13-18 ticks; a move never seen before costs a beat more; knowing the fight sharpens it by about 80 ms.
func test_reaction_times() -> void:
	await _start(&"parry", false)
	_bot._seen[&"lunge"] = 3
	for i: int in 200:
		assert_int(_bot.reaction_ticks(&"lunge")).is_between(13, 18)
	_bot._seen.clear()
	for i: int in 50:
		assert_int(_bot.reaction_ticks(&"lunge")).is_between(15, 21)
	_bot.knows = true
	for i: int in 200:
		assert_int(_bot.reaction_ticks(&"lunge")).is_between(8, 13)


## It answers a tell no sooner than its reaction time after the move's start signal, and it writes the log the balance pass needs.
func test_it_reads_tells_late_and_logs_the_fight() -> void:
	await _start(&"parry", false)
	_room.hero.max_hp = 60
	_room.hero.hp = 60
	# The test drives the move it needs (the lead's full gate on Build 1: in the wide Hall the brain had not picked the Snatch by the time the
	# log was read): the Snatch is forced, twice, and the test waits for the bot to have seen it and answered a tell.
	_room.desire.forced_queue.append(&"lunge")
	_room.desire.forced_queue.append(&"lunge")
	for i: int in 1800:
		await _wait(1)
		if int(_bot.starts.get(&"lunge", 0)) >= 2 and not _bot.first_input_after_tell.is_empty() and i >= 600:
			break
	assert_int(_bot.starts.size()).override_failure_message("it saw no move in 30 s").is_greater(0)
	assert_int(int(_bot.starts.get(&"lunge", 0))).override_failure_message("the forced Snatch never started in 30 s: %s" % str(_bot.starts)).is_greater(0)
	assert_bool(_bot.first_input_after_tell.is_empty()).override_failure_message("it never answered a tell: %s" % str(_bot.answers)).is_false()
	for t: int in _bot.first_input_after_tell:
		assert_int(t).override_failure_message("answered a tell after %d ticks" % t).is_greater_equal(13)
	var res: Dictionary = _bot.result()
	for k: String in ["style", "knows", "result", "seconds", "phase_s", "moves", "hits_taken", "wrong_reads", "panics"]:
		assert_bool(res.has(k)).override_failure_message("no %s in the log" % k).is_true()
	var lunge: Dictionary = (res["moves"] as Dictionary).get("lunge", {}) as Dictionary
	assert_int(int(lunge.get("starts", 0))).override_failure_message("no Snatch in the log's moves: %s" % str((res["moves"] as Dictionary).keys())).is_greater(0)
	assert_bool((res["phase_s"] as Dictionary).has("chamber")).is_true()
	assert_str(JSON.stringify(res)).contains("\"moves\"")


## The three styles play differently: the ranged one keeps away, the parry one stays in reach.
func test_styles_keep_their_distance() -> void:
	await _start(&"ranged", true)
	_room.hero.max_hp = 60
	_room.hero.hp = 60
	var far: int = 0
	for i: int in 600:
		await _wait(1)
		if i >= 200 and absf(_room.hero.global_position.x - _room.desire.global_position.x) > 120.0:
			far += 1
	assert_int(far).override_failure_message("ranged was beyond 120 px for %d of 400 ticks" % far).is_greater(120)  # Run 17 A: it now veils in and Snatches at a shooter more often (the Hall's balance); the ranged style still keeps away most of the time


# Run 63 flip proof (the lead's helper, docs/goal63/FLIP_PROOF.md): this suite reads the OLD (OFF) side of these rows; pinned OFF for each case, restored after.
const _R63_PINNED: Array[StringName] = [&"r63_combat"]
var _r63_saved: Dictionary = {}


func _r63_pin_rows() -> void:
	for id: StringName in _R63_PINNED:
		if not _r63_saved.has(id):  # a re-pin after a clear keeps the first saved value
			_r63_saved[id] = F2Tunables.value(id)
		F2Tunables.set_value(id, false)


func _r63_unpin_rows() -> void:
	for id: StringName in _r63_saved:
		var v: Variant = _r63_saved[id]
		F2Tunables.set_value(id, v if v != null else _r63_default(id))
	_r63_saved.clear()


func _r63_default(id: StringName) -> bool:
	match id:
		&"r63_combat": return F2Tunables.R63_COMBAT_DEFAULT
		&"r63_three_weapons": return F2Tunables.R63_THREE_WEAPONS_DEFAULT
		&"r63_yard": return F2Tunables.R63_YARD_DEFAULT
		&"r63_snow": return F2Tunables.R63_SNOW_DEFAULT
		&"r63_wasteland": return F2Tunables.R63_WASTELAND_DEFAULT
		&"r63_beacons": return F2Tunables.R63_BEACONS_DEFAULT
		&"r63_light": return F2Tunables.R63_LIGHT_DEFAULT
		&"r63_boss_fs": return F2Tunables.R63_BOSS_FS_DEFAULT
		&"r63_boss_wh": return F2Tunables.R63_BOSS_WH_DEFAULT
		&"r63_last_fight": return F2Tunables.R63_LAST_FIGHT_DEFAULT
		&"r63_grades": return F2Tunables.R63_GRADES_DEFAULT
		&"r63_profile": return F2Tunables.R63_PROFILE_DEFAULT
		&"r63_smooth": return F2Tunables.R63_SMOOTH_DEFAULT
		&"r63_songs": return F2Tunables.R63_SONGS_DEFAULT
		&"r63_sfx": return F2Tunables.R63_SFX_DEFAULT
		&"r63_steps_all": return F2Tunables.R63_STEPS_ALL_DEFAULT
		&"r63_ambience": return F2Tunables.R63_AMBIENCE_DEFAULT
	return false

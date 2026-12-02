extends GdUnitTestSuite
## Run 16 lane D: the boss presence UI and the death beat's look.
##   * BossBar: marks at the stage lines of data/bosses/desire.json (0.66, 0.33), spent as Events.boss_stage_changed says, set again by a new phase.
##   * BossNameCard: paints a beat's card when its text is a boss's name, plays on Events.boss_intro when no beat showed it and it is not a retry.
##   * DeathLid: shuts in hard steps on Events.finale_retry(phase, false), opens on (phase, true), never stays shut.
##   * The awakening: the opening keeps his eye dark until the beat's ignite mark; with the row OFF it is lit from the start.

var _layer: CanvasLayer
var _boss: Dummy
var _bar: BossBar


class Dummy:
	extends Node
	var health: Health = Health.new()
	var started: bool = true
	var state: StringName = &"fight"
	var phase: int = 1


func before_test() -> void:
	F2Tunables.clear_for_test()
	FinaleRoom.skip_beats = false
	FinaleRoom.retry_pending = false
	BossNameCard.last_beat_card.clear()
	BossNameCard.names.clear()
	BossNameCard.last_retry_frame = -100000


func after_test() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_boss = null
	_bar = null
	FinaleRoom.skip_beats = false
	FinaleRoom.retry_pending = false
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _setup() -> void:
	_layer = CanvasLayer.new()
	get_tree().root.add_child(_layer)
	_boss = Dummy.new()
	_boss.health.max_hp = 200
	_boss.health.hp = 200
	_boss.add_child(_boss.health)
	_layer.add_child(_boss)
	_bar = BossBar.new()
	_bar.boss = _boss
	_bar.title = "DESIRE"
	_bar.notch = 0.0
	_layer.add_child(_bar)
	await _wait(2)


func test_the_stage_lines_come_from_desire_json() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BossBar.STAGE_DATA)) as Dictionary
	var want: Array = d.get("stage_lines", [0.66, 0.33]) as Array
	var got: Array[float] = BossBar.stage_lines()
	assert_int(got.size()).is_equal(want.size())
	for i: int in got.size():
		assert_float(got[i]).is_equal_approx(float(want[i]), 0.0001)
	assert_float(got[0]).is_greater(got[1])  # highest first: the first line he crosses is mark 0


func test_the_bar_marks_its_stages_and_spends_them() -> void:
	await _setup()
	assert_int(_bar.marks.size()).is_equal(0)  # no stages until the boss says so (the Golem has none)
	Events.boss_stage_changed.emit(_boss, &"chamber", 0)
	assert_int(_bar.marks.size()).is_equal(2)
	assert_int(_bar.stage).is_equal(0)
	var x0: int = (640 - BossBar.W) / 2
	assert_int(_bar.mark_x(0)).is_between(x0 + 1, x0 + BossBar.W - 1)
	assert_int(_bar.mark_x(1)).is_less(_bar.mark_x(0))  # the bar empties leftward: 33% is left of 66%
	assert_int(_bar.mark_x(0)).is_equal(x0 + 1 + roundi(float(BossBar.W - 2) * _bar.marks[0]))
	var other: Node = Node.new()
	Events.boss_stage_changed.emit(other, &"chamber", 2)  # another boss: not this bar
	other.free()
	assert_int(_bar.stage).is_equal(0)
	_boss.health.hp = 120
	Events.boss_stage_changed.emit(_boss, &"chamber", 1)
	assert_int(_bar.stage).is_equal(1)
	assert_int(_bar.flash_i).is_equal(0)
	assert_int(_bar.mark_flash).is_equal(BossBar.MARK_FLASH_F)
	await _wait(BossBar.MARK_FLASH_F + 3)
	assert_int(_bar.mark_flash).is_equal(0)
	Events.boss_stage_changed.emit(_boss, &"chamber", 2)
	assert_int(_bar.flash_i).is_equal(1)
	Events.boss_stage_changed.emit(_boss, &"chamber", 3)  # the phase is won: both spent, no new flash
	assert_int(_bar.stage).is_equal(3)
	Events.boss_stage_changed.emit(_boss, &"ledge", 0)  # the next phase: the marks are whole again
	assert_int(_bar.stage).is_equal(0)
	_bar.queue_redraw()
	await get_tree().process_frame  # the draw path runs without an error


func test_the_name_card_paints_a_boss_name_and_leaves_other_cards_alone() -> void:
	await _setup()
	assert_bool(BeatOverlay.card_painter.is_valid()).is_true()
	var before: int = BossNameCard.paints
	assert_bool(BossNameCard.paint_beat_card(_bar, "Desire", 30, 150)).is_true()
	assert_int(BossNameCard.paints).is_equal(before + 1)
	assert_bool(BossNameCard.paint_beat_card(_bar, "THE LEDGE", 30, 150)).is_false()  # a place name: the plain card
	F2Tunables.set_value(BossNameCard.ROW, false)
	assert_bool(BossNameCard.paint_beat_card(_bar, "DESIRE", 30, 150)).is_false()
	F2Tunables.set_value(BossNameCard.ROW, true)
	# it arrives letter by letter and leaves the way it came
	assert_int(BossNameCard.letters_at("DESIRE", 0, 150)).is_equal(0)
	assert_int(BossNameCard.letters_at("DESIRE", 9, 150)).is_between(1, 3)
	assert_int(BossNameCard.letters_at("DESIRE", 40, 150)).is_equal(6)
	assert_int(BossNameCard.letters_at("DESIRE", 148, 150)).is_equal(0)
	assert_int(BossNameCard.rule_len(100, 0, 150)).is_less(20)
	assert_int(BossNameCard.rule_len(100, BossNameCard.RULE_F, 150)).is_equal(100)
	assert_int(BossNameCard.rule_len(100, 149, 150)).is_less(20)
	# lower right, inside the screen, above a 40 px bottom bar
	assert_int(BossNameCard.RIGHT_X - BossNameCard.name_width("DESIRE") - 20).is_greater(320)
	assert_int(BossNameCard.BASE_Y + 8).is_less(360 - 28)


func test_boss_intro_plays_the_card_once_and_never_on_a_retry() -> void:
	await _setup()
	var card: BossNameCard = _bar.name_card
	assert_object(card).is_not_null()
	Events.boss_intro.emit(_boss, "Desire")
	assert_int(card.shown).is_equal(1)
	assert_str(card.text).is_equal("DESIRE")
	await _wait(BossNameCard.CARD_F + 2)
	assert_int(card.age).is_equal(-1)  # gone by itself
	BossNameCard.paint_beat_card(_bar, "DESIRE", 10, 150)  # the entry scene has just shown it
	Events.boss_intro.emit(_boss, "DESIRE")
	assert_int(card.shown).is_equal(1)
	assert_str(card.skipped_why).contains("entry scene")
	BossNameCard.last_beat_card.clear()
	FinaleRoom.skip_beats = true  # a phase jump: straight in
	Events.boss_intro.emit(_boss, "DESIRE")
	assert_int(card.shown).is_equal(1)
	assert_str(card.skipped_why).is_equal("retry")
	FinaleRoom.skip_beats = false
	Events.finale_retry.emit(&"chamber", true)  # a real retry: the room has cleared its flags by the time the fight starts
	Events.boss_intro.emit(_boss, "DESIRE")
	assert_int(card.shown).is_equal(1)
	assert_str(card.skipped_why).is_equal("retry")
	BossNameCard.last_retry_frame = -100000
	Events.boss_intro.emit(_boss, "DESIRE")  # a first meeting with no entry scene: the card plays
	assert_int(card.shown).is_equal(2)


func test_the_death_lid_shuts_in_hard_steps_opens_and_never_stays_shut() -> void:
	await _setup()
	var lid: DeathLid = _bar.lid
	assert_object(lid).is_not_null()
	assert_float(lid.closed_share()).is_equal(0.0)
	Events.finale_retry.emit(&"chamber", false)
	assert_str(String(lid.mode)).is_equal("shut")
	var seen: Array[float] = []
	for i: int in DeathLid.WAIT_F + DeathLid.STEP_F * DeathLid.SHUT_STEPS.size() + 2:
		await _wait(1)
		var k: float = lid.closed_share()
		if seen.is_empty() or seen[-1] != k:
			seen.append(k)
	assert_array(seen).is_equal([0.0, 0.4, 0.7, 0.9, 1.0])  # the blow is seen, then four hard steps: no fade
	assert_float(lid.closed_share()).is_equal(1.0)
	Events.finale_retry.emit(&"chamber", true)
	assert_str(String(lid.mode)).is_equal("open")
	await _wait(DeathLid.OPEN_HOLD_F + DeathLid.STEP_F * DeathLid.OPEN_STEPS.size() + 2)
	assert_str(String(lid.mode)).is_equal("idle")
	assert_float(lid.closed_share()).is_equal(0.0)
	lid.shut()  # the phase never says it is live: the lid opens by itself
	lid.f = DeathLid.SHUT_MAX_F - 2
	await _wait(4)
	assert_str(String(lid.mode)).is_equal("open")
	await _wait(30)
	assert_float(lid.closed_share()).is_equal(0.0)
	F2Tunables.set_value(DeathLid.ROW, false)
	assert_bool(DeathLid.on()).is_false()


func test_the_opening_keeps_his_eye_dark_until_the_awakening() -> void:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", true)
	HeroHud.enabled = false
	GameState.reset()
	var room: OpeningFall = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate() as OpeningFall
	room.name = "World"
	get_tree().root.add_child(room)
	await _wait(30)
	var e: EyeTrail = EyeTrail.of(room.hero)
	assert_object(e).is_not_null()
	assert_bool(room.awake).is_false()
	assert_bool(e.lit).override_failure_message("his eye is lit before the awakening").is_false()
	assert_bool(e.visible).is_false()
	for i: int in 200:
		await _wait(1)
		if room.stage == &"lesson":
			break
	# headless: the beat is refused, so its marks run at once and the lessons start (the opening never blocks)
	assert_str(String(room.stage)).is_equal("lesson")
	assert_array(room.awaken_marks).is_equal([&"hush", &"ignite", &"release"])
	assert_bool(room.awake).is_true()
	assert_bool(e.lit).is_true()
	assert_bool(e.still).is_false()
	assert_bool(room.sky.paused).is_false()
	assert_bool(room.hero.input.enabled).is_true()
	get_tree().root.remove_child(room)
	room.queue_free()
	HeroHud.enabled = true
	# the row OFF: lit from the start, no beat
	F2Tunables.set_value(OpeningFall.AWAKEN_ROW, false)
	var room2: OpeningFall = (load("res://rooms/finale/opening.tscn") as PackedScene).instantiate() as OpeningFall
	room2.name = "World"
	get_tree().root.add_child(room2)
	await _wait(20)
	var e2: EyeTrail = EyeTrail.of(room2.hero)
	assert_bool(e2.lit).is_true()
	for i2: int in 120:
		await _wait(1)
		if room2.stage == &"lesson":
			break
	assert_array(room2.awaken_marks).is_empty()
	get_tree().root.remove_child(room2)
	room2.queue_free()

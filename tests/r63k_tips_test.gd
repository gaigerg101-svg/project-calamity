extends GdUnitTestSuite
## Run 63 lane K (C6 the one tip line; C3 the HUD's weapon row): rows pinned on both sides.
##   OFF (both K rows): no tip is queued; the HUD row owns nothing to draw.
##   ON: a requested tip shows for show_f ticks in the goal plate's place (up() true), counts per profile in its own file (tests: user://tests/), never
##   more than max_shows; the words fill {KEY:<action>} with the bound key; a foe coming near holds a tip for the fight's first second.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const TROOPER: String = "res://game/enemies/wasteland/trooper.tscn"

var _hero: Hero = null
var _tips: R63Tips = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R63Tips.tips_path = "user://tests/r63k_tips.cfg"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(R63Tips.tips_path))
	R63Tips.reset_for_test()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_tips):
		_tips.free()
	_tips = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R63Tips.reset_for_test()
	R60Upgrades.r62_showing = false
	R63Tips.tips_path = "user://r63_tips.cfg"
	HeroHud.enabled = true
	F2Tunables.end_test()


func _rows(combat: bool, weapons: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_COMBAT, combat)
	F2Tunables.set_value(R63Scope.ROW_THREE_WEAPONS, weapons)


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _node() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_tips = R63Tips.new()
	_tips.hero = _hero
	get_tree().root.add_child(_tips)


func test_off_nothing_is_queued() -> void:
	_rows(false, false)
	assert_bool(R63Tips.on()).is_false()
	R63Tips.request(&"switch")
	assert_int(R63Tips._queue.size()).is_equal(0)
	assert_int(R63Hud.row_w()).is_equal(0)


func test_on_the_same_tip_waits_before_it_shows_again() -> void:
	_rows(true, true)
	_node()
	await _wait(2)
	R63Tips.request(&"switch")
	await _wait(2)
	assert_bool(R63Tips.up()).is_true()
	await _wait(int(R63Tips.data().get("show_f", 180)) + 2)
	R63Tips.request(&"switch")  # the same fight's next flyer: dropped (again_after_s)
	assert_int(R63Tips._queue.size()).is_equal(0)
	assert_int(R63Tips.count(&"switch")).is_equal(1)


func test_on_a_tip_shows_counts_and_stops_after_three() -> void:
	_rows(true, true)
	R63Tips.data()["again_after_s"] = 0  # this case reads the count, not the wait
	_node()
	await _wait(2)
	for i: int in 3:
		R63Tips.request(&"switch")
		await _wait(2)
		assert_bool(R63Tips.up()).override_failure_message("show %d" % i).is_true()
		assert_str(String(_tips.show_id)).is_equal("switch")
		await _wait(int(R63Tips.data().get("show_f", 180)) + 2)
		assert_bool(R63Tips.up()).is_false()
	assert_int(R63Tips.count(&"switch")).is_equal(3)
	assert_bool(R63Tips.can_show(&"switch")).is_false()
	R63Tips.request(&"switch")
	assert_int(R63Tips._queue.size()).is_equal(0)
	var cf: ConfigFile = ConfigFile.new()
	assert_int(cf.load(R63Tips.tips_path)).is_equal(OK)
	assert_int(int(cf.get_value("shown", "switch", 0))).is_equal(3)


func test_on_words_are_six_or_fewer_and_name_the_key() -> void:
	_rows(true, false)
	for id: Variant in (R63Tips.data().get("tips", {}) as Dictionary).keys():
		var s: String = R63Tips.words(StringName(String(id)))
		assert_bool(s.contains("{")).override_failure_message(s).is_false()
		assert_int(s.split(" ", false).size()).override_failure_message(s).is_less_equal(6)


func test_on_the_tab_cue_wins_over_a_tip_already_up() -> void:
	_rows(true, true)
	_node()
	await _wait(2)
	R63Tips.request(&"switch")
	await _wait(2)
	assert_bool(R63Tips.up()).is_true()
	R60Upgrades.r62_showing = true  # the Tab cue starts while the tip is up (readers round 2: both drawn in one box)
	await _wait(2)
	assert_bool(R63Tips.up()).override_failure_message("the cue wins: the tip gives way").is_false()
	assert_int(R63Tips.count(&"switch")).override_failure_message("a tip that gave way is not counted").is_equal(0)
	R60Upgrades.r62_showing = false
	await _wait(3)
	assert_bool(R63Tips.up()).override_failure_message("it shows after the cue").is_true()


func test_on_a_fight_first_second_holds_a_tip() -> void:
	_rows(true, false)
	_node()
	await _wait(2)
	var e: IchorEnemy = (load(TROOPER) as PackedScene).instantiate() as IchorEnemy
	e.position = _hero.global_position + Vector2(120.0, 0.0)
	_hero.get_parent().add_child(e)
	_made.append(e)
	await _wait(2)
	R63Tips.request(&"special")
	await _wait(20)
	assert_bool(R63Tips.up()).override_failure_message("held in the fight's first second").is_false()
	await _wait(60)
	assert_bool(R63Tips.up()).is_true()

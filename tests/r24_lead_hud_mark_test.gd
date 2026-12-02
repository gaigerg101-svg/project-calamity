extends GdUnitTestSuite
## Run 24 lead: the checkpoint mark (lane A's look: his eye's opal glint, assets/hero_fx/r24/save_mark.png) plays once on the HUD when the chain
## saves a room (Chain.log gets "room:<id>"), right of "LV n", ~1.3 s, then it is gone; nothing outside the chain starts it.

var _hud: HeroHud
var _log0: Array[String] = []
var _active0: bool = false


func before_test() -> void:
	_log0 = Chain.log.duplicate()
	_active0 = Chain.active
	Chain.log.clear()
	Chain.active = false
	_hud = HeroHud.new()


func after_test() -> void:
	_hud.free()
	Chain.log.clear()
	Chain.log.append_array(_log0)
	Chain.active = _active0


func test_a_room_save_plays_the_mark_once_for_about_1_3_s() -> void:
	_hud._watch_chain_save()  # the first tick: nothing saved yet
	assert_int(_hud.save_marks).is_equal(0)
	Chain.log.append("opening")
	_hud._watch_chain_save()
	assert_int(_hud.save_marks).override_failure_message("the opening is not a save").is_equal(0)
	Chain.log.append("room:yard")
	_hud._watch_chain_save()
	assert_int(_hud.save_marks).is_equal(1)
	assert_int(_hud.save_mark_frame()).is_equal(0)
	var ticks: int = 0
	while _hud.save_mark_frame() >= 0 and ticks < 400:
		_hud._watch_chain_save()
		ticks += 1
	assert_int(ticks).override_failure_message("~1.3 s (6 drawings, 79 ticks)").is_between(70, 90)
	assert_int(_hud.save_marks).is_equal(1)
	assert_bool(ResourceLoader.exists(HeroHud.SAVE_MARK)).is_true()
	var tex: Texture2D = load(HeroHud.SAVE_MARK) as Texture2D
	assert_int(tex.get_width()).is_equal(HeroHud.SAVE_MARK_PX * HeroHud.SAVE_MARK_TICKS.size())
	assert_int(tex.get_height()).is_equal(HeroHud.SAVE_MARK_PX)


func test_a_hud_born_in_a_room_the_chain_just_saved_shows_it() -> void:
	Chain.active = true
	Chain.where = &"room"
	Chain.log.append("room:gallery")
	_hud._watch_chain_save()
	assert_int(_hud.save_marks).is_equal(1)
	Chain.where = &""

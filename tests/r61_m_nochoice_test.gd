extends GdUnitTestSuite
## Run 61 lane M (the lead, 12:08: S's Rot Serpent clip played ost_12_choice with R61 NO CHOICE ON): with B's row R61 NO CHOICE ON the director
## never plays the choice track on any boss: no plea moment, no fall to near silence; the boss track runs to the death and the kill's hand-over
## (a hard cut, 2 s, the Victory at -4 dB). OFF: Run 60's plea and choice exactly. Pins R60 MUSIC, R61 SONGS and R61 NO CHOICE on both sides.
## The stand-in boss is Run 60's (tests/r60_m_fake_boss.gd: group "bosses", started, state, fight_over).

const DT: float = 0.05
const FakeBoss: GDScript = preload("res://tests/r60_m_fake_boss.gd")
var ost: MusicOst = null
var boss: Node = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R60Scope.register_f2()
	R61Scope.register_f2()
	MusicOst.register_f2()
	F2Tunables.set_value(R60Scope.ROW_MUSIC, true)
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	ost = MusicOst.new()
	ost.virtual = true
	add_child(ost)
	ost.set_process(false)
	boss = FakeBoss.new()
	add_child(boss)


func after_test() -> void:
	if ost != null and is_instance_valid(ost):
		ost.free()
	if boss != null and is_instance_valid(boss):
		boss.free()
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, false)
	F2Tunables.set_value(R61Scope.ROW_SONGS, false)
	F2Tunables.set_value(R60Scope.ROW_MUSIC, false)


func _run(zone: StringName, seconds: float) -> void:
	ost.place_override = zone
	for i: int in roundi(seconds / DT):
		ost.step(DT)


func _starts(track: String) -> int:
	var n: int = 0
	for e: Dictionary in ost.track_log:
		if e["track"] == track:
			n += 1
	return n


func _fight_to_plea_then_death(zone: StringName) -> void:
	_run(zone, 5.0)
	boss.set(&"started", true)
	boss.set(&"state", &"fight")
	_run(zone, 1.2)
	boss.set(&"state", &"plea")  # a boss at 1 HP (B stops the plea at its source too; this proves the director alone)
	GameState.music_cue.emit(&"drop")
	_run(zone, 2.0)


func test_no_choice_on_never_plays_the_choice_track() -> void:
	F2Tunables.set_value(R61Scope.ROW_NO_CHOICE, true)
	for zone: StringName in [&"forest_boss", &"snow_boss", &"wasteland_boss", &"final_boss"]:
		for songs: bool in [false, true]:
			F2Tunables.set_value(R61Scope.ROW_SONGS, songs)
			ost.free()
			boss.free()
			ost = MusicOst.new()
			ost.virtual = true
			add_child(ost)
			ost.set_process(false)
			boss = FakeBoss.new()
			add_child(boss)
			_fight_to_plea_then_death(zone)
			assert_float(ost.world_mult()).override_failure_message("%s: the boss track fell at the plea" % zone).is_greater(0.99)
			boss.emit_signal(&"fight_over", &"killed")
			_run(zone, 3.0)
			assert_int(_starts("ost_12_choice")).override_failure_message("%s songs %s: the choice track played" % [zone, songs]).is_equal(0)
			assert_bool(ost.moments.any(func(m: String) -> bool: return m.begins_with("plea"))).is_false()
			assert_bool(ost.moments.any(func(m: String) -> bool: return m.begins_with("killed"))).is_true()
			assert_int(_starts("ost_32_victory")).is_equal(1)  # the kill's hand-over: 2 s, then the Victory


func test_no_choice_off_keeps_run60_plea_and_choice() -> void:
	_fight_to_plea_then_death(&"forest_boss")
	assert_int(_starts("ost_12_choice")).is_equal(1)
	assert_float(ost.world_mult()).is_less(0.1)

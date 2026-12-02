extends GdUnitTestSuite
## Run 57 lane W: NO move hurts before its first live tick, and nothing live is drawn before it (the lead's 00:34 finding: stomp, belly_drop, sweep and vent_burst
## hurt on ticks 1-7, before any mark). Data-driven: every move of data/bosses/r57_boss.json the boss has code for is begun with the hero standing at three spots
## (under the belly, at 60 px, at 260 px in front) and ticked to its first live tick: zero hurts, zero live marks; a warn mark is never drawn before tick 8 (F2).
## Pins: R57 WASTELAND BOSS ON (after F2Tunables.clear_for_test()).
## Seen red: the lead's balance diagnosis (00:34) logged the hurts on ticks 1-7 on 3853b3e3a; this test was written after the fix and not run against that head.

const FIRST_LIVE: Dictionary = {"ram": 41, "charge_stomp": 41, "leap_slam": 84}
var _room: R57Arena = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	R57Scope.register_f2()
	F2Tunables.set_value(R57Scope.ROW_BOSS, true)
	F2Tunables.set_value(R57Scope.ROW_MOONSHOT, false)  # the moonshot pinned OFF here (r57_w_moonshot_test holds the ON side): a default flip never changes this suite
	HeroHud.enabled = false
	GameState.reset()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	BossDeath.release_all()
	R57ProbeKit.release_all()
	R57Arena.reset_for_test()
	R57Boss.reset_for_test()
	R57Scope.force_arena = -1
	F2Tunables.end_test()


func _first_live(id: String, d: Dictionary) -> int:
	if FIRST_LIVE.has(id):
		return int(FIRST_LIVE[id])
	if id == "mortar":
		return int((d["lands_f"] as Array)[0])
	if id == "vent_fan":
		return int((d["lands_f"] as Array)[0])
	return int(d.get("tell_f", 30))


func test_no_move_hurts_or_draws_live_before_its_first_live_tick() -> void:
	var moves: Dictionary = R57Boss.data()["moves"] as Dictionary
	var checked: int = 0
	for id: String in moves.keys():
		for dx: float in [0.0, 60.0, 260.0]:
			_room = R57ProbeKit.make(get_tree())
			await get_tree().physics_frame
			await get_tree().physics_frame
			if not _room.boss.has_method(StringName("_mv_" + id)):
				_room.free()
				_room = null
				break
			var d: Dictionary = moves[id] as Dictionary
			R57ProbeKit.start(_room, StringName(id), 900.0, dx, 3 if (d.get("phases", [1]) as Array).has(3.0) and not (d.get("phases", [1]) as Array).has(1.0) else 1)
			var hurt: Array[int] = [0]
			var cb: Callable = func(_p: Vector2, _dd: int) -> void: hurt[0] += 1
			Events.hero_hurt.connect(cb)
			var first: int = _first_live(id, d)
			var bad: String = ""
			for t: int in first - 1:
				await get_tree().physics_frame
				_room.boss.gap_f = 9999
				var bt: int = _room.boss.move_t
				for m: Dictionary in _room.boss.danger_marks():
					if m["stage"] == &"live" and String(m["shape"]) not in ["shell", "shot"] and bad == "":
						bad = "%s live %s at move tick %d (dx %d)" % [id, String(m["shape"]), bt, int(dx)]
					if m["stage"] == &"warn" and bt < 8 and bad == "":
						bad = "%s warn %s at move tick %d < 8" % [id, String(m["shape"]), bt]
				if _room.boss.state != &"move":
					break
			Events.hero_hurt.disconnect(cb)
			assert_str(bad).override_failure_message(bad).is_equal("")
			assert_int(hurt[0]).override_failure_message("%s hurt him before tick %d (dx %d)" % [id, first, int(dx)]).is_equal(0)
			checked += 1
			_room.free()
			_room = null
	assert_int(checked).is_greater_equal(15)

extends GdUnitTestSuite
## Run 06 C0 (GG, 8 Nov: "The grapple needs to be a lot slower and more balanced", how fast it pulls you "is way too fast"). Measured on the
## real hero with injected input, a wall face 120 px away, three F2 GRAPPLE presets:
##   BALANCED (default): the hook flies 14 px/tick and visibly travels, the pull starts at about 2 px/tick and eases up to about 5.5, eases down
##     over the last 24 px, letting go keeps some speed (capped at 7 px/tick), the jump off the rope adds 1 px/tick
##   SLOW: the same shape, slower   OLD: the Run 03 A3 feel (30 px/tick hook, 8 -> 20 px/tick pull)
## The numbers are written to logs/lane_c/c0_grapple_numbers.txt (the report quotes them).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const CHEST_Y: float = FLOOR_Y - 30.0
const NUMBERS: String = "res://logs/lane_c/c0_grapple_numbers.txt"

var _hero: Hero
var _numbers: Array[String] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	# R63K begin: the flip's old-default pin (this suite proves Run 62's pace / hook keep / class gates; FEEL > R63 COMBAT and SKILLS > R63 THREE
	# WEAPONS ON turn it red: K's flip scans, 05:14 / 05:49), value-only
	R63Scope.register_f2()  # the rows exist first: a later register (the lab's Loadout setup) would set an unregistered row to its default
	F2Tunables.set_value(&"r63_combat", false)
	F2Tunables.set_value(&"r63_three_weapons", false)
	# R63K end
	F2Tunables.set_value(&"grapple_style", 1.0)  # Run 07 main: these cases test the Run 03 / Run 06 grapple (GRAPPLE STYLE 1); TERRARIA is r7_main_grapple_test
	HeroHud.enabled = false
	_numbers.clear()
	Input.action_release(&"grapple")


func after_test() -> void:
	for a: StringName in [&"grapple", &"jump", &"move_right", &"move_left", &"move_up", &"move_down", &"attack_a"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()
	if not _numbers.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/lane_c"))
		var f: FileAccess = FileAccess.open(NUMBERS, FileAccess.READ_WRITE if FileAccess.file_exists(NUMBERS) else FileAccess.WRITE)
		if f != null:
			f.seek_end()
			for n: String in _numbers:
				f.store_line(n)


func _arena(preset: int, wall_x: float = 120.0, high: bool = false) -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	HeroCombat.showcase_only = false
	_hero.relics.set_from(["line"])
	F2Tunables.set_value(&"grapple_preset", preset)
	var aim_y: float = CHEST_Y - (60.0 if high else 4.0)
	_hero.grapple.aim_point = Vector2(wall_x + 40.0, aim_y)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(110.0, 0.0)
	MoveKit.box(_hero.get_parent(), Rect2(wall_x, 200, 60, 400))
	return _hero


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Presses the grapple key; returns the ticks until the hook latched (-1 = never).
func _throw_and_latch(max_ticks: int = 60) -> int:
	Input.action_press(&"grapple")
	await _wait(1)
	Input.action_release(&"grapple")
	for i: int in max_ticks:
		if _hero.grapple.latches > 0:
			return i + 1
		await _wait(1)
	return -1


## Runs the pull to the hold. Returns {ticks, speeds: Array[float] (commanded px/tick per pull tick), steps: Array[float] (the real move per tick)}.
func _pull() -> Dictionary:
	var speeds: Array[float] = []
	var steps: Array[float] = []
	var last: Vector2 = _hero.global_position
	var n: int = 0
	while _hero.grapple.phase == Grapple.PHASE_PULL and n < 400:
		await _wait(1)
		n += 1
		if _hero.grapple.phase == Grapple.PHASE_PULL:
			speeds.append(_hero.grapple.pull_speed_now)
		steps.append(_hero.global_position.distance_to(last))
		last = _hero.global_position
	return {"ticks": n, "speeds": speeds, "steps": steps}


func _max_of(a: Array[float]) -> float:
	var m: float = 0.0
	for v: float in a:
		m = maxf(m, v)
	return m


func _note(line: String) -> void:
	_numbers.append(line)


func _series(a: Array[float]) -> String:
	var out: PackedStringArray = []
	for v: float in a:
		out.append("%.1f" % v)
	return " ".join(out)


# ------------------------------------------------------------------ the defaults
func test_balanced_is_the_default_and_its_numbers_are_f1_fields() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	assert_int(Grapple.preset()).is_equal(Grapple.PRESET_BALANCED)
	var row: Dictionary = F2Tunables.row(&"grapple_preset")
	assert_bool(row.is_empty()).override_failure_message("no F2 GRAPPLE PRESET row").is_false()
	assert_float(float(row["default"])).is_equal(1.0)
	assert_float(float(row["lo"])).is_equal(0.0)
	assert_float(float(row["hi"])).is_equal(2.0)
	var t: TuningData = _hero.tuning
	assert_float(t.grapple_throw_px_f).is_equal(14.0)
	assert_float(t.grapple_pull_start_px_f).is_equal(2.0)
	assert_float(t.grapple_pull_max_px_f).is_equal(5.5)
	assert_float(t.grapple_ease_out_px).is_equal(24.0)
	assert_int(t.grapple_keep_f).is_equal(12)
	assert_float(t.grapple_release_cap_px_f).is_equal(7.0)
	# F1 shows every ranged TuningData value: the new ones are ranged exports
	var names: Array[String] = []
	for p: Dictionary in t.get_property_list():
		names.append(String(p["name"]))
	for n: String in ["grapple_throw_px_f", "grapple_pull_start_px_f", "grapple_pull_max_px_f", "grapple_pull_accel_px_f", "grapple_ease_out_px",
			"grapple_end_px_f", "grapple_keep_f", "grapple_release_cap_px_f", "grapple_jump_boost_px_f"]:
		assert_bool(names.has(n)).override_failure_message("TuningData has no %s" % n).is_true()
	# the shipped hero.tres does not carry them yet: the code defaults are in force
	assert_float(_hero.grapple.num(&"max")).is_equal(5.5)
	assert_float(_hero.grapple.num(&"start")).is_equal(2.0)


# ------------------------------------------------------------------ BALANCED
func test_balanced_the_hook_visibly_travels() -> void:
	_arena(1)
	await _wait(2)
	var t_throw: int = await _throw_and_latch()
	assert_int(t_throw).override_failure_message("the hook never latched").is_greater(0)
	# 120 px at 14 px/tick: 9 ticks (the Run 03 hook: 4)
	assert_int(t_throw).override_failure_message("the hook took %d ticks for 120 px" % t_throw).is_between(7, 12)
	_note("C0 BALANCED throw: the hook latches %d ticks after the key press for a wall 120 px away (OLD: 4)" % t_throw)


func test_balanced_pull_starts_slow_eases_up_and_down() -> void:
	_arena(1)
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var x0: float = _hero.global_position.x
	var r: Dictionary = await _pull()
	var speeds: Array[float] = r["speeds"]
	var steps: Array[float] = r["steps"]
	assert_str(String(_hero.grapple.phase)).is_equal("hold")
	assert_bool(speeds.size() >= 6).override_failure_message("the pull lasted %d ticks" % speeds.size()).is_true()
	assert_float(speeds[0]).override_failure_message("the pull's first tick is %.1f px/tick" % speeds[0]).is_between(1.0, 3.0)
	assert_float(_max_of(speeds)).override_failure_message("top pull speed %.1f px/tick" % _max_of(speeds)).is_between(4.5, 6.5)
	# it eases up: the speed never falls before it is near the end
	var peak_at: int = speeds.find(_max_of(speeds))
	for i: int in range(1, peak_at):
		assert_float(speeds[i]).override_failure_message("speed fell at tick %d: %s" % [i, _series(speeds)]).is_greater_equal(speeds[i - 1] - 0.76)
	# it eases down: the last speeds are slower than the top and the very last is the slowest part
	var last_speed: float = speeds[speeds.size() - 1]
	assert_float(last_speed).override_failure_message("the pull ends at %.1f px/tick: %s" % [last_speed, _series(speeds)]).is_less(_max_of(speeds) * 0.6)
	# nothing in the real movement is faster than the top speed (+ one whole-pixel step of slack)
	assert_float(_max_of(steps)).override_failure_message("a real step of %.1f px" % _max_of(steps)).is_less_equal(6.6)
	var moved: float = _hero.global_position.x - x0
	assert_float(moved).override_failure_message("the hand moved %.1f px" % moved).is_greater(80.0)
	_note("C0 BALANCED pull: %d ticks (%.2f s) for %.0f px; commanded px/tick: %s" % [r["ticks"], float(r["ticks"]) / 60.0, moved, _series(speeds)])


func test_balanced_is_at_least_three_times_slower_than_old_over_120_px() -> void:
	_arena(2)
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var old: Dictionary = await _pull()
	MoveKit.drop(_hero)
	_hero = null
	_arena(1)
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var bal: Dictionary = await _pull()
	var ratio: float = float(bal["ticks"]) / float(maxi(1, int(old["ticks"])))
	assert_float(ratio).override_failure_message("balanced %d ticks against old %d" % [bal["ticks"], old["ticks"]]).is_greater_equal(3.0)
	assert_float(_max_of(old["speeds"])).override_failure_message("OLD tops at %.1f" % _max_of(old["speeds"])).is_greater(14.0)
	_note("C0 pull time over 120 px: OLD %d ticks, BALANCED %d ticks (x%.1f), OLD top %.1f px/tick, BALANCED top %.1f" % [old["ticks"], bal["ticks"], ratio, _max_of(old["speeds"]), _max_of(bal["speeds"])])


func test_slow_is_slower_than_balanced() -> void:
	_arena(0)
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var slow: Dictionary = await _pull()
	assert_float(_max_of(slow["speeds"])).override_failure_message("SLOW tops at %.1f" % _max_of(slow["speeds"])).is_between(2.5, 4.3)
	assert_float(float((slow["speeds"] as Array[float])[0])).is_between(0.8, 2.3)
	MoveKit.drop(_hero)
	_hero = null
	_arena(1)
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	var bal: Dictionary = await _pull()
	assert_int(int(slow["ticks"])).override_failure_message("SLOW %d ticks, BALANCED %d" % [slow["ticks"], bal["ticks"]]).is_greater(int(bal["ticks"]))
	_note("C0 SLOW pull: %d ticks, top %.1f px/tick; BALANCED %d ticks" % [slow["ticks"], _max_of(slow["speeds"]), bal["ticks"]])


func test_old_is_the_run_03_feel() -> void:
	_arena(2)
	await _wait(2)
	var t_throw: int = await _throw_and_latch()
	assert_int(t_throw).is_between(1, 6)
	await _wait(1)
	assert_float(_hero.grapple.hook_speed()).is_equal(30.0)
	assert_float(_hero.grapple.pull_speed_at(0)).is_equal(8.0)
	assert_float(_hero.grapple.pull_speed_at(10)).is_equal(20.0)
	assert_float(_hero.grapple.num(&"keep")).is_equal(24.0)
	assert_float(_hero.grapple.num(&"cap")).is_equal(0.0)


func test_the_speed_curve_by_function() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var g: Grapple = _hero.grapple
	# BALANCED: 2 at tick 0, +0.25 a tick, 5.5 from tick 14
	assert_float(g.pull_speed_at(0)).is_equal(2.0)
	assert_float(g.pull_speed_at(4)).is_equal_approx(3.0, 0.001)
	assert_float(g.pull_speed_at(14)).is_equal_approx(5.5, 0.001)
	assert_float(g.pull_speed_at(60)).is_equal(5.5)
	# eased: full speed 24 px or more from the stop, then proportional, never under the end speed
	assert_float(g.eased(5.5, 30.0)).is_equal(5.5)
	assert_float(g.eased(5.5, 24.0)).is_equal(5.5)
	assert_float(g.eased(5.5, 12.0)).is_equal_approx(2.75, 0.001)
	assert_float(g.eased(5.5, 1.0)).is_equal(1.0)
	assert_float(g.eased(5.5, 0.0)).is_equal(1.0)
	var prev: float = 99.0
	for left: int in range(30, -1, -1):
		var s: float = g.eased(5.5, float(left))
		assert_float(s).is_less_equal(prev + 0.0001)
		prev = s


# ------------------------------------------------------------------ letting go
func test_a_jump_off_the_pull_keeps_some_speed_capped() -> void:
	_arena(1, 220.0, true)  # a wall 220 px away and high: a long pull, the jump comes at top speed
	await _wait(2)
	assert_int(await _throw_and_latch()).is_greater(0)
	await _wait(24)  # past the ease-up
	assert_str(String(_hero.grapple.phase)).is_equal("pull")
	var v_pull: float = _hero.velocity.length()
	Input.action_press(&"jump")
	await _wait(2)
	Input.action_release(&"jump")
	assert_int(_hero.grapple.releases).is_equal(1)
	var rel: Dictionary = _hero.grapple.last_release
	var cap: float = 7.0 * 60.0
	assert_float(float(rel["speed"])).override_failure_message("released at %.0f px/s, cap %.0f" % [float(rel["speed"]), cap]).is_less_equal(cap + 1.0)
	assert_float(float(rel["speed"])).override_failure_message("released at %.0f px/s after pulling at %.0f" % [float(rel["speed"]), v_pull]).is_greater(v_pull * 0.7)
	assert_float(float(rel["boost"])).is_equal_approx(60.0, 0.5)
	assert_bool(_hero.grapple.keeping()).is_true()
	assert_int(_hero.grapple.keep_until - int(rel["tick"])).override_failure_message("kept %d ticks" % (_hero.grapple.keep_until - int(rel["tick"]))).is_between(11, 13)
	_note("C0 BALANCED release (jump): pulled at %.0f px/s, released at %.0f px/s (cap %.0f), speed kept %d ticks" % [v_pull, float(rel["speed"]), cap, _hero.grapple.keep_until - int(rel["tick"])])


func test_the_cap_holds_a_fast_swing_release() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_hero.relics.set_from(["line"])
	HeroCombat.showcase_only = false
	var g: Grapple = _hero.grapple
	g.phase = Grapple.PHASE_PULL
	_hero.velocity = Vector2(900.0, -300.0)
	g.release(&"drop")
	assert_float(_hero.velocity.length()).override_failure_message("a drop kept %.0f px/s" % _hero.velocity.length()).is_less_equal(7.0 * 60.0 + 1.0)
	# the old preset has no cap
	F2Tunables.set_value(&"grapple_preset", 2)
	g.phase = Grapple.PHASE_PULL
	_hero.velocity = Vector2(900.0, -300.0)
	g.release(&"drop")
	assert_float(_hero.velocity.length()).is_greater(900.0)


func test_the_night_02_switch_still_gives_the_flat_old_pull() -> void:
	_arena(1)
	F2Tunables.set_value(&"a3_grapple_v2", false)
	await _wait(2)
	var t_throw: int = await _throw_and_latch()
	assert_int(t_throw).is_greater_equal(9)  # 12 px per tick
	await _wait(1)
	assert_float(_hero.grapple.pull_speed_now).override_failure_message("the Night 02 pull is a flat 11 px/tick").is_between(10.0, 11.5)

extends GdUnitTestSuite
## Run 59 F (N12; GG 30 Nov 18:20: "needs proper resswan and screen fade rather than a snappy black screen"): FEEL > R59 FADES (`r59_fades`,
## read through R59Scope.fades()), pinned ON and OFF in every case.
## ON: ChainVeil.fade_then closes one dither level a tick (16 ticks), runs `then` once at full ink, opens one level a tick; never a jump of
## more than one level (1/16 of the screen) in a tick; DeathFall's open and the respawn blink go one level a tick too.
## OFF: fade_then runs `then` at once with no veil; DeathFall opens in four whole steps (Run 58 exactly).

var _calls: int = 0
var _levels: Array[int] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R58Scope.register_f2()
	R59Scope.register_f2()
	_calls = 0
	_levels.clear()
	_clear()


func after_test() -> void:
	_clear()
	F2Tunables.end_test()


func _clear() -> void:
	for n: Node in get_tree().root.get_children():
		if n is ChainVeil or n is DeathFall:
			n.free()
	ChainVeil.current = null
	DeathFall.current = null


func _row(on: bool) -> void:
	F2Tunables.set_value(R59Scope.ROW_FADES, on)
	assert_bool(R59Scope.fades()).is_equal(on)


func _then() -> void:
	_calls += 1


func _veil_level() -> int:
	var v: ChainVeil = ChainVeil.current
	return v.level if v != null and is_instance_valid(v) else 0


func test_with_the_row_off_fade_then_runs_at_once_and_draws_nothing() -> void:
	_row(false)
	ChainVeil.fade_then(get_tree(), _then)
	assert_int(_calls).is_equal(1)
	assert_object(ChainVeil.current).is_null()


func test_with_the_row_on_the_ink_closes_one_level_a_tick_runs_then_once_and_opens_one_level_a_tick() -> void:
	_row(true)
	ChainVeil.fade_then(get_tree(), _then)
	ChainVeil.fade_then(get_tree(), _then)  # a second call joins the first: its then runs too, once each, at full ink
	assert_int(_calls).is_equal(0)  # nothing cuts at once
	var calls_at_full: int = -1
	var full_ticks: int = 0
	var t: int = 0
	while t < 120:
		await get_tree().physics_frame
		t += 1
		var lv: int = _veil_level()
		_levels.append(lv)
		if lv >= 16:
			full_ticks += 1
			if calls_at_full < 0:
				calls_at_full = _calls
		if ChainVeil.current == null and t > 4:
			break
	assert_int(_calls).is_equal(2)
	assert_int(calls_at_full).is_equal(2)  # then ran on the tick the ink was full, not before
	var max_step: int = 0
	var first_full: int = _levels.find(16)
	for i: int in range(1, _levels.size()):
		max_step = maxi(max_step, absi(_levels[i] - _levels[i - 1]))
	assert_int(max_step).is_less_equal(1)  # never a jump to black in one tick
	assert_int(first_full).is_between(14, 17)  # 0.25-0.3 s to full ink
	var last_ink: int = _last_ink()
	assert_int(last_ink - _levels.rfind(16)).is_between(14, 18)  # 0.25-0.3 s back to clear
	assert_object(ChainVeil.current).is_null()  # gone once open


func _last_ink() -> int:
	for i: int in range(_levels.size() - 1, -1, -1):
		if _levels[i] > 0:
			return i
	return -1


func _death_open_steps(on: bool) -> int:
	_row(on)
	var d: DeathFall = DeathFall.new()
	d.name = "DeathFall"
	d.r59_slow = R59Scope.fades()
	get_tree().root.add_child(d)
	d.level = 16
	d.mode = &"open"
	var lv: Array[int] = [16]
	for i: int in 40:
		await get_tree().physics_frame
		if not is_instance_valid(d):
			lv.append(0)
			break
		lv.append(d.level)
	var m: int = 0
	for i: int in range(1, lv.size()):
		m = maxi(m, lv[i - 1] - lv[i])
	if is_instance_valid(d):
		d.free()
	DeathFall.current = null
	return m


func test_a_deaths_ink_opens_one_level_a_tick_with_the_row_on_and_in_four_steps_off() -> void:
	assert_int(await _death_open_steps(true)).is_less_equal(1)
	assert_int(await _death_open_steps(false)).is_equal(4)


## Critic 7: a fade asked while one is opening closes again on LAYER (over the HUD) and runs every then once.
func test_a_fade_asked_while_one_opens_closes_again_and_runs_each_then_once() -> void:
	_row(true)
	ChainVeil.fade_then(get_tree(), _then)
	var t: int = 0
	while t < 80:
		await get_tree().physics_frame
		t += 1
		var v: ChainVeil = ChainVeil.current
		if v != null and is_instance_valid(v) and v.mode == &"open" and v.level < 16 and v.level > 4:
			break
	assert_int(_calls).is_equal(1)
	ChainVeil.fade_then(get_tree(), _then)
	assert_int(ChainVeil.current.layer).is_equal(ChainVeil.LAYER)
	t = 0
	while t < 120 and ChainVeil.current != null:
		await get_tree().physics_frame
		t += 1
		_levels.append(_veil_level())
	assert_int(_calls).is_equal(2)
	var max_step: int = 0
	for i: int in range(1, _levels.size()):
		max_step = maxi(max_step, absi(_levels[i] - _levels[i - 1]))
	assert_int(max_step).is_less_equal(1)


## Critic 5: a boss retry keeps its reload tick (R58 FLOW's 60): the ink starts 16 ticks before it and opens in 8; OFF: nothing drawn.
func test_a_boss_retry_keeps_its_reload_tick_with_the_row_on() -> void:
	_row(true)
	F2Tunables.set_value(R58Scope.ROW_FLOW, true)
	assert_int(R58Flow.restart_f(110)).is_equal(60)
	assert_int(R58Flow.restart_f(110) - ChainVeil.R59_CLOSE_F).is_equal(44)
	ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
	var full_at: int = -1
	var t: int = 0
	while t < 60 and ChainVeil.current != null:
		await get_tree().physics_frame
		t += 1
		if full_at < 0 and _veil_level() >= 16:
			full_at = t
	assert_int(full_at).is_between(14, 17)  # full ink at the reload's tick (44 + 16 = 60)
	assert_int(t - full_at).is_less_equal(ChainVeil.R59_SAME_F + ChainVeil.OPEN_FROM + ChainVeil.R59_RETRY_OPEN_F + 2)
	_row(false)
	ChainVeil.fade_then(get_tree(), Callable(), ChainVeil.R59_RETRY_OPEN_F)
	assert_object(ChainVeil.current).is_null()

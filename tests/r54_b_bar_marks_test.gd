extends GdUnitTestSuite
## Run 54 lane B (BUGS_B B5; R54 BOSS FIXES). The boss bar (game/ui/boss_bar.gd) drew one phase notch at 0.5 for every boss and nothing ever blinked it,
## while Rimefang and the Sapheart change at 66 / 33 % and the Serpent at 50 %. With the row ON a boss that declares `r54_phase_lines()` gets the
## stage marks at its own lines (a tooth ahead, a dim tick once crossed, the cream blink on the crossing tick); the finale's bar (notch 0, its own marks)
## is untouched; OFF: Run 53's notch. Seen red on Run 53's code (notch 0.5, no marks; the bosses had no lines).

const ROW: StringName = &"r54_boss_fixes"

var _bar: BossBar = null
var _boss: FakeBoss = null
var _sboss: Node2D = null


class FakeBoss:
	extends Node2D
	var health: Health = Health.new()
	var started: bool = true
	var state: StringName = &"fight"
	var lines: Array = [0.66, 0.33]

	func _init() -> void:
		health.max_hp = 100
		health.hp = 100
		add_child(health)

	func r54_phase_lines() -> Array:
		return lines


class StaticLinesBoss:
	extends Node2D
	var health: Health = Health.new()
	var started: bool = true
	var state: StringName = &"fight"

	func _init() -> void:
		health.max_hp = 100
		health.hp = 100
		add_child(health)

	static func r54_phase_lines() -> Array:
		return [0.5]


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	HeroHud.death_active = false


func after_test() -> void:
	if is_instance_valid(_bar):
		_bar.free()
	if is_instance_valid(_boss):
		_boss.free()
	if is_instance_valid(_sboss):
		_sboss.free()
	_sboss = null
	_bar = null
	_boss = null
	F2Tunables.end_test()


func _make(row_on: bool) -> void:
	F2Tunables.set_value(ROW, row_on)
	_boss = FakeBoss.new()
	get_tree().root.add_child(_boss)
	_bar = BossBar.new()
	_bar.boss = _boss
	_bar.title = "TEST"
	get_tree().root.add_child(_bar)


func _ticks(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func test_b5_the_marks_sit_at_the_bosss_own_lines_and_blink_when_crossed() -> void:
	_make(true)
	await _ticks(2)
	assert_float(_bar.notch).override_failure_message("the 0.5 notch is still drawn").is_equal(0.0)
	assert_int(_bar.marks.size()).override_failure_message("no marks at the boss's lines").is_equal(2)
	if _bar.marks.size() != 2:
		return
	assert_float(_bar.marks[0]).is_equal_approx(0.66, 0.001)
	assert_float(_bar.marks[1]).is_equal_approx(0.33, 0.001)
	assert_int(_bar.stage).is_equal(0)
	_boss.health.hp = 60  # crosses 0.66
	await _ticks(1)
	assert_int(_bar.stage).is_equal(1)
	assert_int(_bar.flash_i).is_equal(0)
	assert_int(_bar.mark_flash).override_failure_message("the crossed mark does not blink").is_greater(0)
	_boss.health.hp = 20  # crosses 0.33
	await _ticks(1)
	assert_int(_bar.stage).is_equal(2)
	assert_int(_bar.flash_i).is_equal(1)


func test_b5_rimefang_the_sapheart_and_the_serpent_declare_their_data_lines() -> void:
	var got: Dictionary = {"rimefang": RimefangR46.r54_phase_lines(), "sapheart": Sapheart.r54_phase_lines(), "serpent": RotSerpent.r54_phase_lines()}
	var want: Dictionary = {"rimefang": [0.66, 0.33], "sapheart": [0.66, 0.33], "serpent": [0.5]}
	for k: String in want.keys():
		var g: Array = got[k] as Array
		assert_int(g.size()).override_failure_message("%s: %s" % [k, str(g)]).is_equal((want[k] as Array).size())
		for i: int in mini(g.size(), (want[k] as Array).size()):
			assert_float(float(g[i])).is_equal_approx(float((want[k] as Array)[i]), 0.001)


func test_b5_a_static_phase_lines_method_is_read_through_the_instance() -> void:
	F2Tunables.set_value(ROW, true)
	_sboss = StaticLinesBoss.new()
	get_tree().root.add_child(_sboss)
	_bar = BossBar.new()
	_bar.boss = _sboss
	get_tree().root.add_child(_bar)
	await _ticks(2)
	assert_int(_bar.marks.size()).override_failure_message("the bar did not read a static r54_phase_lines (the real bosses declare it static)").is_equal(1)


func test_the_finale_bar_and_the_row_off_are_run_53() -> void:
	_make(true)
	_bar.notch = 0.0  # the finale's bar (finale.gd / desire_arena.gd): its own stage marks from desire.json
	await _ticks(2)
	assert_int(_bar.marks.size()).override_failure_message("the finale's bar took the boss's lines").is_equal(0)
	_bar.free()
	_boss.free()
	_make(false)
	await _ticks(2)
	assert_float(_bar.notch).is_equal(0.5)
	assert_int(_bar.marks.size()).is_equal(0)

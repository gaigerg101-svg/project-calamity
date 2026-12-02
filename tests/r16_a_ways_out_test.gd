extends GdUnitTestSuite
## Run 16 lane A: the ways out of a blow, with a DRIVEN hero (real key presses on a real hero), and F14: the dash's invincible ticks are honoured.
## For each press tick the move is played once; the test prints the window (the ticks on which that answer works) so the report can say how wide
## each way out is in ticks, and asserts it is wide enough for a person (docs/design/DESIRE_FIGHT.md section 4, F3 and F14).

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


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


func after_test() -> void:
	_drop()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _drop() -> void:
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.hero.input.mouse_override = null
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_drop()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	F2Tunables.set_value(&"desire_ai", false)  # it does only what the test starts


## Play `move` once from `gap` px with the hero pressing `action` on move tick `press` (holding `hold` ticks; `toward` = also hold the direction to
## it, for a dash through). True when he was hurt.
func _hurt_with(move: StringName, gap: float, action: StringName, press: int, hold: int, toward: bool) -> bool:
	await _load()
	_d._fx = 600.0
	_d._snap()
	_hero.global_position = Vector2(600.0 - gap, FinaleRoom.FLOOR_Y)
	await _wait(2)
	_hero.input.mouse_override = _d.global_position + Vector2(0.0, -44.0)
	var hp0: int = _hero.hp
	_d.start_attack(move)
	var total: int = int(_d.mv["total"])
	for i: int in total + 4:
		if i == press:
			if toward:
				Input.action_press(&"move_right")
			Input.action_press(action)
		if i == press + hold:
			Input.action_release(action)
		if i == press + hold + 8 and toward:
			Input.action_release(&"move_right")
		await _wait(1)
	return _hero.hp < hp0


func _window(move: StringName, gap: float, action: StringName, from: int, to: int, hold: int, toward: bool, step: int = 1) -> Array[int]:
	var ok: Array[int] = []
	for p: int in range(from, to + 1, step):
		if not await _hurt_with(move, gap, action, p, hold, toward):
			ok.append(p)
	return ok


## The longest run of consecutive sampled ticks in a window, in ticks (step = the sampling step).
func _run_len(ok: Array[int], step: int = 1) -> int:
	var best: int = 0
	var cur: int = 0
	var last: int = -99
	for p: int in ok:
		cur = cur + 1 if p == last + step else 1
		last = p
		best = maxi(best, cur)
	return best * step


## The Snatch from 200 px (its blow is on ticks 44-52): a hero who does nothing is hit; jump, parry and dash-through each have a window of press
## ticks that works. A person's timing wanders by about +-4 ticks, so a way out needs about 6 ticks or more to be fair as a main answer.
func test_three_ways_out_of_the_snatch() -> void:
	assert_bool(await _hurt_with(&"lunge", 200.0, &"skill", 999, 1, false)).override_failure_message("a hero who stands still must be hit").is_true()
	var jump: Array[int] = await _window(&"lunge", 200.0, &"jump", 26, 50, 12, false, 2)
	var parry: Array[int] = await _window(&"lunge", 200.0, &"parry", 38, 50, 2, false)
	var dash: Array[int] = await _window(&"lunge", 200.0, &"dash", 38, 50, 2, true)
	print("WAYS_OUT lunge@200 jump %s (run %d)" % [str(jump), _run_len(jump, 2)])
	print("WAYS_OUT lunge@200 parry %s (run %d)" % [str(parry), _run_len(parry)])
	print("WAYS_OUT lunge@200 dash_through %s (run %d)" % [str(dash), _run_len(dash)])
	assert_int(_run_len(jump, 2)).override_failure_message("jump window %s" % str(jump)).is_greater_equal(6)
	assert_int(_run_len(parry)).override_failure_message("parry window %s" % str(parry)).is_greater_equal(4)
	assert_int(_run_len(dash)).override_failure_message("dash-through window %s" % str(dash)).is_greater_equal(6)


## F14: the dash's invincible ticks are honoured. Standing in the claws' path he is hit; dashing INTO the blow on the right tick he is not, although
## the claws pass through him (the dash moves him toward it, never out of its line).
func test_f14_the_dash_is_invincible_through_the_blow() -> void:
	assert_bool(await _hurt_with(&"lunge", 150.0, &"skill", 999, 1, false)).is_true()
	var ok: Array[int] = await _window(&"lunge", 150.0, &"dash", 40, 48, 2, true)
	print("WAYS_OUT lunge@150 dash_through %s (run %d)" % [str(ok), _run_len(ok)])
	assert_bool(ok.is_empty()).override_failure_message("no dash tick got him through the Snatch").is_false()


## The Rake from 60 px (its blow is on ticks 36-42, 30 px tall): jump it, or walk back out of its 80 px reach.
func test_ways_out_of_the_rake() -> void:
	assert_bool(await _hurt_with(&"rake", 60.0, &"skill", 999, 1, false)).override_failure_message("a hero who stands still must be hit").is_true()
	var jump: Array[int] = await _window(&"rake", 60.0, &"jump", 18, 40, 12, false, 2)
	print("WAYS_OUT rake@60 jump %s (run %d)" % [str(jump), _run_len(jump, 2)])
	assert_int(_run_len(jump, 2)).override_failure_message("jump window %s" % str(jump)).is_greater_equal(6)
	var away: Array[int] = []
	for p: int in [4, 10, 16, 22]:
		await _load()
		_d._fx = 600.0
		_d._snap()
		_hero.global_position = Vector2(540.0, FinaleRoom.FLOOR_Y)
		await _wait(2)
		var hp0: int = _hero.hp
		_d.start_attack(&"rake")
		for i: int in 60:
			if i == p:
				Input.action_press(&"move_left")
			await _wait(1)
		Input.action_release(&"move_left")
		if _hero.hp == hp0:
			away.append(p)
	print("WAYS_OUT rake@60 walk_away from tick %s" % str(away))
	assert_bool(away.has(4) and away.has(10)).override_failure_message("walking away from tick 4 or 10 did not clear the Rake: %s" % str(away)).is_true()

extends GdUnitTestSuite
## Run 58 lane B, item 2 (docs/goal58/BOSS_STD.md section 1 v2): the Rot Serpent's head on a rig, behind BOSSES > R58 BOSS STANDARD.
##   * every move forced (start_attack) with the row ON: through its tell the head shows >= 4 distinct wind-up drawings (erupt and arch: the breach at
##     the crack), and while a move runs no head drawing is held over 12 ticks (a drawing = its sheet row; its angle column does not count);
##   * NO BALANCE CHANGE: the same forced moves with the row OFF and ON on one seed: the same table_log (ids, start ticks, damage), the same head path
##     (the head's position every tick) and the same hurtbox rects;
##   * the row OFF: r58b_on() is false and the tube's r58 uniforms stay 0 (the shader then renders today's tube).
## Pins: R36 FOREST BOSS ON, R45 SERPENT NEW BODY ON (its default), R58 BOSS STANDARD on both sides by case. Seen red: test_the_tell_shows_four_drawings
## before the rig (r58b_on() did not exist: the suite did not parse); the hold test was red at first on the lunge's travel (one strike drawing).

const SCENE: String = "res://rooms/boss/forest_boss.tscn"
const MOVES: Array[StringName] = [&"lunge", &"burst", &"root_lance", &"seed_spray", &"erupt", &"arch"]

var _room: Node2D = null
var _boss: RotSerpent = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Sapheart.register_f2()
	RotSerpent.register_r36()
	R58Scope.register_f2()
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, true)
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, false)
	RotSerpent._d36 = {}


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	for n: Node in get_tree().root.get_children():
		if n is AnimatedSprite2D:
			n.free()
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()
	RotSerpent._d36 = {}


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "RotSerpentR58BTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as RotSerpent
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_hero.input.set_lock(&"sapheart_approach", false)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(6)
	_boss.gap_f = 9999
	_hero.max_hp = 99
	_hero.hp = 99


## One forced move; per tick: (head row or -1, sub, head pos, hurtbox rects); ends when the move is over or after `cap` ticks.
func _film(id: StringName, cap: int = 420) -> Array[Dictionary]:
	# the same start on both sides (the two rooms load one tick apart): the head under the floor at x 300, the hero at his spawn, the clocks at 0
	_boss._reset_trail(Vector2(300.0, _boss.under_y()), Vector2.LEFT)
	_boss.tick = 0
	_boss.hurt_f = 0
	_boss.flash_f = 0
	_hero.global_position = Vector2(-270.0, 320.0)
	_hero.velocity = Vector2.ZERO
	_boss.rng.seed = 58
	_boss.start_attack(id)
	var rows: Array[Dictionary] = []
	for t: int in cap:
		await get_tree().physics_frame
		_hero.hp = 99
		var boxes: Array[Rect2] = []
		for hb: Hurtbox in _boss.parts:
			boxes.append(hb.global_rect() if hb.enabled else Rect2())
		var breach: bool = _boss.state == &"attack" and _boss.attack_id in [&"erupt", &"arch"] and _boss.sub == 2
		rows.append({"row": (_boss.r58b_breach_row() if breach else _boss.r58b_head_row()) if RotSerpent.r58b_on() else -1, "sub": _boss.sub, "tell": _boss.r58b_tell(), "head": _boss.head, "boxes": boxes,
				"state": _boss.state, "breach": _boss.state == &"attack" and _boss.attack_id in [&"erupt", &"arch"] and _boss.sub == 2})
		if _boss.state != &"attack":
			break
	_boss.gap_f = 9999
	return rows


func test_the_tell_shows_four_drawings_and_no_hold_over_12() -> void:
	F2Tunables.set_value(R58Scope.ROW_BOSS_STD, true)
	await _load()
	assert_bool(RotSerpent.r58b_on()).is_true()
	for id: StringName in MOVES:
		var rows: Array[Dictionary] = await _film(id)
		var tell_rows: Dictionary = {}
		var held: int = 0
		var last: int = -2
		var worst: int = 0
		for r: Dictionary in rows:
			if float(r["tell"]) >= 0.0:
				tell_rows[int(r["row"])] = true
			if r["state"] != &"attack":
				continue
			if int(r["row"]) == last:
				held += 1
			else:
				held = 1
				last = int(r["row"])
			# the idle swim under the floor is the review's exception: a head below the floor shows nothing
			if (r["head"] as Vector2).y < _boss.floor_y + 40.0:
				worst = maxi(worst, held)
		assert_int(tell_rows.size()).override_failure_message("%s: %d distinct drawings in its tell" % [id, tell_rows.size()]).is_greater_equal(4)
		assert_int(worst).override_failure_message("%s: a drawing held %d ticks" % [id, worst]).is_less_equal(12)
		await _wait(2)


func test_no_balance_change_on_and_off() -> void:
	var sides: Array = []
	for on: bool in [false, true]:
		F2Tunables.set_value(R58Scope.ROW_BOSS_STD, on)
		await _load()
		var log: Array = []
		for id: StringName in [&"lunge", &"erupt", &"burst"]:
			var rows: Array[Dictionary] = await _film(id)
			for r: Dictionary in rows:
				log.append([(r["head"] as Vector2).round(), r["boxes"]])
		sides.append({"log": log, "table": _boss.table_log.duplicate(true)})
		_room.free()
		_room = null
		await _wait(2)
	assert_int((sides[0]["log"] as Array).size()).is_equal((sides[1]["log"] as Array).size())
	assert_bool(str(sides[0]["log"]) == str(sides[1]["log"])).override_failure_message("the head's path or a hurtbox moved with the row ON").is_true()
	assert_str(str(sides[0]["table"])).is_equal(str(sides[1]["table"]))


func test_off_draws_todays_head_and_tube() -> void:
	await _load()
	assert_bool(RotSerpent.r58b_on()).is_false()
	await _film(&"lunge", 80)
	var tube: Node = _room.find_child("SerpentTube", true, false)
	if tube != null:
		var m: ShaderMaterial = tube.get(&"mat") as ShaderMaterial
		assert_float(float(m.get_shader_parameter(&"r58_wave_amp"))).is_equal(0.0)
		assert_float(float(m.get_shader_parameter(&"r58_flash_r"))).is_equal(0.0)

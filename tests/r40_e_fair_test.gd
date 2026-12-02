extends GdUnitTestSuite
## Run 40 lane E (fairness first, docs/goal40/ITER_E.md): the enemy-side changes that the in-room probe measured.
##   * the Frozen Pilgrim starts a shove only at a hero on his own level (data shove_dy_px 24): a hero rising or falling in a jump onto his hood (the documented answer) is not
##     shoved mid-air, so the 30-tick tell always starts when the hero can answer it; on his level the shove comes as before;
##   * walkers (the Pilgrim, the cubs) keep to their own ground; with R40 SNOW FAIR OFF it is Run 39 exactly (no overlay, the Pilgrim walks off the lip);
##   * the Cairn Warden's band (R40 SNOW FAIR ON, lead 20:55) is low and short enough to JUMP (ENEMIES.md, rule P4): its top never above 42 px, live <= 24 ticks; a hero with
##     his feet 46 px up for the whole beam is never hit, one standing on the floor is.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	IchorCub.busy_until = 0
	SnowEnemies.busy_until = 0


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	IchorCub.busy_until = 0
	SnowEnemies.busy_until = 0
	SnowEnemies.reset_overlay_for_test()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _place(path: String, dx: float, ledge: bool = false) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp", ledge)
		_hero.invulnerable = true
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _hold_hero(at: Vector2, ticks: int, e: IchorEnemy) -> int:
	var tells: int = 0
	for _i: int in ticks:
		await get_tree().physics_frame
		_hero.global_position = at
		_hero.velocity = Vector2.ZERO
		if e.state == &"tell" or e.state == &"attack":
			tells += 1
	return tells


func test_the_pilgrim_shoves_only_a_hero_on_his_own_level() -> void:
	var e: FrozenPilgrim = _place("res://game/enemies/snow/frozen_pilgrim.tscn", 36.0) as FrozenPilgrim
	e.facing = -1
	await _hold_hero(Vector2(0.0, FLOOR_Y), 2, e)
	SnowEnemies.busy_until = 0
	var up: int = await _hold_hero(Vector2(0.0, FLOOR_Y - 30.0), 90, e)  # 30 px up: the low part of a jump onto his hood
	assert_int(up).override_failure_message("he began a shove at a hero 30 px over his level (in a jump): %d ticks of tell/strike" % up).is_equal(0)
	assert_int(e.shoves).is_equal(0)
	var level: int = await _hold_hero(Vector2(0.0, FLOOR_Y), 90, e)
	assert_int(level).override_failure_message("on his own level the shove must still come").is_greater(30)
	assert_int(e.shoves).is_greater_equal(1)


## The ledge arena: the upper floor ends at x 200, the lower floor is 160 px down. He waits below, 280 px on: the walker comes to its lip and stops there.
func _walker_at_the_lip(path: String) -> IchorEnemy:
	var e: IchorEnemy = _place(path, 120.0, true)
	var below: Vector2 = Vector2(400.0, FLOOR_Y + 160.0)
	await _hold_hero(below, 480, e)  # 22 px/s: about 4.4 s from x 120 to past the lip, with its spawn and its turn first
	return e


func test_a_pilgrim_and_a_cub_keep_to_their_own_ground() -> void:
	var p: IchorEnemy = await _walker_at_the_lip("res://game/enemies/snow/frozen_pilgrim.tscn")
	assert_float(p.global_position.y).override_failure_message("the Pilgrim walked off his ledge (y %.0f)" % p.global_position.y).is_less(FLOOR_Y + 20.0)
	assert_float(p.global_position.x).is_less_equal(200.0)
	assert_float(p.global_position.x).override_failure_message("he should walk up to his lip").is_greater(150.0)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	var c: IchorEnemy = _place("res://game/enemies/snow/ichor_cub.tscn", 120.0, true)
	await _hold_hero(Vector2(560.0, FLOOR_Y + 160.0), 300, c)  # out of its pounce's height window: it can only walk to him
	assert_float(c.global_position.y).override_failure_message("the cub walked off its ledge (y %.0f)" % c.global_position.y).is_less(FLOOR_Y + 20.0)


func test_with_r40_snow_fair_off_run_39_exactly() -> void:
	F2Tunables.set_value(SnowEnemies.FAIR_ROW, false)  # after clear_for_test() (before_test)
	SnowEnemies.overlay_override = {"spawns": {"x": {"dx": 70}}, "add": [{"piece": "trail", "id": "y", "kind": "pilgrim", "x": 10.0, "y": 0.0}]}
	var it: Dictionary = {"k": "spawn", "kind": "pilgrim", "id": "x", "x": 1.0, "y": 2.0}
	assert_bool(is_same(SnowEnemies.placed(it), it)).override_failure_message("OFF: the overlay must not move a spawn").is_true()
	var p: IchorEnemy = await _walker_at_the_lip("res://game/enemies/snow/frozen_pilgrim.tscn")
	assert_float(p.global_position.y).override_failure_message("OFF: Run 39's Pilgrim walks off the lip").is_greater(FLOOR_Y + 100.0)
	SnowEnemies.reset_overlay_for_test()


func _warden_beam_hits(feet_up: float) -> Array[int]:
	F2Tunables.set_value(ShotLooks.ROW, true)
	var cw: CairnWarden = _place("res://game/enemies/snow/cairn_warden.tscn", 150.0) as CairnWarden
	_hero.invulnerable = false
	_hero.hp = _hero.max_hp
	await _hold_hero(Vector2(0.0, FLOOR_Y), 2, cw)
	cw.cooldown_f = 9999  # the test fires it once
	cw.face_hero()
	cw.begin_attack(&"beam")
	var hits: Array[int] = [0, 0]  # [hits, live ticks]
	var cb: Callable = func(_p: Vector2, _d: int) -> void: hits[0] += 1
	Events.hero_hurt.connect(cb)
	for _i: int in 60 + cw.sweep_total() + 4:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, FLOOR_Y - feet_up)
		_hero.velocity = Vector2.ZERO
		if cw.state == &"attack" and cw.hitbox.active:
			hits[1] += 1
	Events.hero_hurt.disconnect(cb)
	_hero.invulnerable = true
	return hits


func test_the_warden_band_is_low_and_short_enough_to_jump() -> void:
	var probe: CairnWarden = _place("res://game/enemies/snow/cairn_warden.tscn", 150.0) as CairnWarden
	await _hold_hero(Vector2(0.0, FLOOR_Y), 2, probe)
	assert_bool(probe.sweeping()).is_true()
	var top: float = probe.band_center(0) + probe._sw("sweep_h_px", 12.0) * 0.5
	assert_float(top).override_failure_message("the band starts %.0f px up: a jump cannot clear it" % top).is_less_equal(42.0)
	probe.free()
	_made.clear()
	var air: Array[int] = await _warden_beam_hits(46.0)
	assert_int(air[1]).override_failure_message("the band is live %d ticks (a jump keeps him up about 24)" % air[1]).is_less_equal(24)
	assert_int(air[1]).is_greater(0)
	assert_int(air[0]).override_failure_message("his feet 46 px up for the whole beam: never hit").is_equal(0)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	SnowEnemies.busy_until = 0
	var ground: Array[int] = await _warden_beam_hits(0.0)
	assert_int(ground[0]).override_failure_message("standing in its row he must be hit").is_greater_equal(1)

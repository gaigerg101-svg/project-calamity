extends GdUnitTestSuite
## Run 37 lane E (docs/goal37/ENEMIES.md): the Snow's five enemies, each asking one question.
##   * every attack's tell >= 30 ticks (a first-met tell) and its recovery >= 30; every sheet has the clips the base class plays;
##   * Frozen Pilgrim: the slab stops a blow from the front (a tink), a blow from above or from behind lands, the slab-out recovery is open;
##   * Cairn Warden: closed stone takes at most 1 a blow, the open heart (the recovery) full damage;
##   * Prayer Bell: tolls on its beat, two shock lines; Rime Wisp: a blow passes through it in the dark, lands in the light; Ichor Cubs: a pair never attacks at once.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const PATHS: Dictionary = {
	&"snow_pilgrim": "res://game/enemies/snow/frozen_pilgrim.tscn",
	&"snow_warden": "res://game/enemies/snow/cairn_warden.tscn",
	&"snow_bell": "res://game/enemies/snow/prayer_bell.tscn",
	&"snow_wisp": "res://game/enemies/snow/rime_wisp.tscn",
	&"snow_cub": "res://game/enemies/snow/ichor_cub.tscn",
}

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	IchorCub.busy_until = 0
	SnowEnemies.busy_until = 0
	RimeWisp._aurora_checked = false
	RimeWisp._aurora_script = null


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	ForestHazards.clear(get_tree())
	for n2: Node in get_tree().get_nodes_in_group(&"forest_hazard"):
		n2.free()
	for n3: Node in get_tree().get_nodes_in_group(&"aurora_light"):
		n3.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	RimeWisp._aurora_checked = false
	RimeWisp._aurora_script = null
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(id: StringName, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: IchorEnemy = (load(String(PATHS[id])) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _blow(e: IchorEnemy, dmg: int, from: Vector2) -> bool:
	var info: HitInfo = HitInfo.new()
	info.attacker = _hero
	info.team = &"hero"
	info.damage = dmg
	info.source_pos = from
	info.contact = e.global_position + Vector2(0.0, -30.0)
	return e.hurtbox.receive(info)


func test_every_snow_enemy_has_its_art_and_a_tell_of_at_least_30_and_a_recovery_of_30() -> void:
	for id: StringName in PATHS.keys():
		var d: Dictionary = IchorEnemy.load_data(id)
		assert_bool(d.is_empty()).override_failure_message("no data for %s" % String(id)).is_false()
		for k: Variant in (d["attacks"] as Dictionary).keys():
			var a: Dictionary = (d["attacks"] as Dictionary)[k] as Dictionary
			assert_int(int(a["tell_f"])).override_failure_message("%s %s tell %d < 30" % [String(id), String(k), int(a["tell_f"])]).is_greater_equal(30)
			assert_int(int(a["recover_f"])).override_failure_message("%s %s recover %d < 30" % [String(id), String(k), int(a["recover_f"])]).is_greater_equal(30)
			assert_str(String(a.get("tell", "red"))).is_equal("red")  # gold stays Rimefang's parry moves
		var art: EnemyArt = EnemyArt.get_for(id, Color.WHITE)
		assert_bool(art.ok).override_failure_message("no art for %s" % String(id)).is_true()
		for c: StringName in [&"idle", &"tell", &"attack", &"hurt", &"death"]:
			assert_bool(art.has_clip(c)).override_failure_message("%s has no %s clip" % [String(id), String(c)]).is_true()
		assert_int(int(d["hp"])).is_between(6, 24)


func test_the_pilgrims_slab_blocks_the_front_and_opens_to_a_jump_and_to_the_back() -> void:
	var e: FrozenPilgrim = _place(&"snow_pilgrim", 300.0) as FrozenPilgrim
	await _wait(40)
	e.facing = -1
	e.state_f = 0
	var hp0: int = e.health.hp
	# a blow from the front at floor level: stopped (a tink)
	_hero.global_position = Vector2(260.0, FLOOR_Y)
	_blow(e, 3, _hero.global_position)
	assert_int(e.health.hp).is_equal(hp0)
	assert_int(e.blocked_hits).is_equal(1)
	# a blow from above (his feet above the slab's top): lands
	_hero.global_position = Vector2(260.0, FLOOR_Y - 60.0)
	_blow(e, 3, _hero.global_position)
	assert_int(e.health.hp).is_less(hp0)
	# a blow from behind lands
	var hp1: int = e.health.hp
	_hero.global_position = Vector2(340.0, FLOOR_Y)
	_blow(e, 2, _hero.global_position)
	assert_int(e.health.hp).is_less(hp1)


func test_the_pilgrims_shove_is_a_30_tick_tell_then_the_slab_is_out_and_he_is_open() -> void:
	var e: FrozenPilgrim = _place(&"snow_pilgrim", 36.0) as FrozenPilgrim
	await _wait(30)
	_hero.global_position = Vector2(0.0, FLOOR_Y)
	e.facing = -1
	var tell_ticks: int = 0
	var saw_recover: bool = false
	for _i: int in 220:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if e.state == &"tell":
			tell_ticks += 1
		if e.state == &"recover":
			saw_recover = true
			var hp: int = e.health.hp
			_hero.global_position = Vector2(-30.0, FLOOR_Y)
			_blow(e, 2, _hero.global_position)
			assert_int(e.health.hp).override_failure_message("the slab-out recovery should be open").is_less(hp)
			break
	assert_int(tell_ticks).is_greater_equal(30)
	assert_bool(saw_recover).is_true()


func test_the_wardens_closed_stone_takes_one_and_its_open_heart_takes_the_blow() -> void:
	var e: CairnWarden = _place(&"snow_warden", 220.0) as CairnWarden
	e.cooldown_f = 9999  # it holds still while the closed-stone blow is tried
	await _wait(40)
	_hero.global_position = Vector2(60.0, FLOOR_Y)
	var hp0: int = e.health.hp
	_blow(e, 6, _hero.global_position)
	assert_int(hp0 - e.health.hp).is_equal(1)  # closed stone: at most 1 a blow
	e.cooldown_f = 0
	var tell_ticks: int = 0
	var saw_open: bool = false
	for _i: int in 400:
		await get_tree().physics_frame
		_hero.global_position = Vector2(60.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if e.state == &"tell":
			tell_ticks += 1
		if e.state == &"recover":
			saw_open = true
			var hp1: int = e.health.hp
			_blow(e, 4, _hero.global_position)
			assert_int(hp1 - e.health.hp).is_greater(1)  # the open heart takes the whole blow
			break
	assert_int(tell_ticks).is_greater_equal(60)
	assert_bool(saw_open).is_true()
	assert_int(e.beams).is_equal(1)


func test_the_bell_tolls_on_its_beat_and_sends_two_shock_lines() -> void:
	var e: PrayerBell = _place(&"snow_bell", 200.0) as PrayerBell
	await _wait(30)
	_hero.global_position = Vector2(100.0, FLOOR_Y)
	var shocks: int = 0
	for _i: int in 260:
		await get_tree().physics_frame
		_hero.global_position = Vector2(100.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		shocks = maxi(shocks, get_tree().get_nodes_in_group(&"forest_hazard").size())
		if e.tolls >= 1 and shocks >= 2:
			break
	assert_int(e.tolls).is_equal(1)
	assert_int(shocks).is_greater_equal(2)


func test_the_wisp_is_a_ghost_in_the_dark_and_solid_in_the_light() -> void:
	var e: RimeWisp = _place(&"snow_wisp", 160.0) as RimeWisp
	await _wait(40)
	assert_float(e.lit).is_equal(1.0)  # no aurora in the room: fully lit
	var hp0: int = e.health.hp
	_blow(e, 2, _hero.global_position)
	assert_int(e.health.hp).is_less(hp0)
	# an aurora that lights nothing: the blow passes through
	var src: GDScript = GDScript.new()
	src.source_code = "extends RefCounted\nstatic func lit_at(_p: Vector2) -> float:\n\treturn 0.0\n"
	src.reload()
	RimeWisp._aurora_script = src
	RimeWisp._aurora_checked = true
	var lamp: Node = Node.new()
	lamp.add_to_group(&"aurora_light")
	get_tree().root.add_child(lamp)
	await _wait(4)
	assert_float(e.lit).is_equal(0.0)
	var hp1: int = e.health.hp
	assert_bool(_blow(e, 2, _hero.global_position)).is_false()
	assert_int(e.health.hp).is_equal(hp1)


func test_a_pair_of_cubs_never_attacks_at_the_same_time() -> void:
	var a: IchorCub = _place(&"snow_cub", 180.0) as IchorCub
	var b: IchorCub = _place(&"snow_cub", 240.0) as IchorCub
	await _wait(40)
	var overlap: int = 0
	var pounces: int = 0
	for _i: int in 600:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		var ba: bool = a.state in [&"tell", &"attack"]
		var bb: bool = b.state in [&"tell", &"attack"]
		if ba and bb:
			overlap += 1
	pounces = a.pounces + b.pounces
	assert_int(overlap).override_failure_message("both cubs attacked at once for %d ticks" % overlap).is_equal(0)
	assert_int(pounces).is_greater_equal(2)


func test_f2_snow_enemies_row_gates_the_enemy() -> void:
	SnowEnemies.register_f2()
	assert_bool(SnowEnemies.enabled()).is_true()
	F2Tunables.set_value(SnowEnemies.ROW, false)
	assert_bool(SnowEnemies.enabled()).is_false()
	var e: IchorEnemy = _place(&"snow_cub", 200.0)
	await _wait(3)
	assert_bool(is_instance_valid(e) and not e.is_queued_for_deletion()).override_failure_message("a cub stood with the row OFF").is_false()
	F2Tunables.set_value(SnowEnemies.ROW, true)
	assert_bool(SnowEnemies.enabled()).is_true()


func test_snow_enemies_take_turns_one_tell_at_a_time_across_kinds() -> void:
	var a: IchorEnemy = _place(&"snow_pilgrim", 40.0)
	var b: IchorEnemy = _place(&"snow_warden", 220.0)
	var c: IchorEnemy = _place(&"snow_bell", 330.0)
	await _wait(40)
	var overlap: int = 0
	var tells: int = 0
	for _i: int in 900:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		a.facing = -1
		var n: int = 0
		for e: IchorEnemy in [a, b, c]:
			if e.state in [&"tell", &"attack"]:
				n += 1
		if n >= 2:
			overlap += 1
		if n >= 1:
			tells += 1
	assert_int(overlap).override_failure_message("two Snow enemies were in a tell or strike at once for %d ticks" % overlap).is_equal(0)
	assert_int(tells).is_greater(60)


func test_a_snow_enemy_dies_in_ice_shards_without_a_ring_and_the_puff_is_gone_in_half_a_second() -> void:
	var e: IchorEnemy = _place(&"snow_pilgrim", 300.0)
	await _wait(10)
	e.die()
	await _wait(2)
	var puffs: Array[Node] = []
	for n: Node in _hero.get_parent().get_children():
		if n is SnowEnemies.DeathPuff:
			puffs.append(n)
	assert_int(puffs.size()).override_failure_message("no ice puff at the Snow enemy's death").is_equal(1)
	assert_int(get_tree().get_nodes_in_group(&"ichor_burst").size()).is_equal(0)  # the base burst's ring is not used
	await _wait(30)
	assert_bool(is_instance_valid(puffs[0])).override_failure_message("the puff stayed on screen").is_false()

extends GdUnitTestSuite
## Run 36 lane B (rules D1, D2, D3, D5, D7): the rot-root serpent's attack table is held by a test.
##   * every move's tell >= 24 ticks (0.4 s), a big one >= 36 (0.6 s), a visible gap (punish_f) >= 30, damage >= 1;
##   * phase 2 shortens the gaps, never the tells; the table (tell, gap, damage) is printed for docs/goal36/ITER_B.md;
##   * the body follows the head's path: a bead sits seg_d[i] px of path behind the head;
##   * nothing hurts during the tell: the erupt's burst lands only after its tell has run out.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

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
	F2Tunables.set_value(RotSerpent.R36_ROW, true)  # the row is OFF by default: these tests are about the new boss
	RotSerpent._d36 = {}


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	# Run 51 Q: the serpent's sheets spawned with no World in the tree land in /root (FxSpawner's last resort) and outlive the room: a later suite
	# counted them (the r29_f_fx gate flake). Free the effect sprites left directly under the root.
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
	_room.name = "RotSerpentR36BTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as RotSerpent
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_hero.input.set_lock(&"sapheart_approach", false)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(6)
	_boss.gap_f = 9999


func test_every_tell_and_gap_meets_the_numbers_and_the_table() -> void:
	var lo: int = R35Combat.tell_min_ticks()
	var big: int = R35Combat.tell_big_min_ticks()
	var gap: int = int(R35Combat.num("gap_min_f", 30.0))
	assert_int(lo).is_equal(24)
	assert_int(big).is_equal(36)
	var lines: Array[String] = []
	var moves: Dictionary = RotSerpent.cfg().get("moves", {}) as Dictionary
	assert_int(moves.size()).is_between(5, 6)
	for k: Variant in moves.keys():
		var j: Dictionary = moves[k] as Dictionary
		var tell: int = int(j.get("tell_f", 0))
		var punish: int = int(j.get("punish_f", 0))
		var dmg: int = int(j.get("damage", 0))
		var is_big: bool = bool(j.get("big", false))
		lines.append("%s tell %d (%.2f s) gap %d (%.2f s) damage %d %s" % [String(k), tell, float(tell) / 60.0, punish, float(punish) / 60.0, dmg, "big" if is_big else ""])
		assert_int(tell).override_failure_message("%s tell %d < %d" % [String(k), tell, lo]).is_greater_equal(lo)
		if is_big:
			assert_int(tell).override_failure_message("%s big tell %d < %d" % [String(k), tell, big]).is_greater_equal(big)
		assert_int(punish).override_failure_message("%s gap %d < %d" % [String(k), punish, gap]).is_greater_equal(gap)
		assert_int(dmg).is_greater_equal(1)
		assert_int(int(j.get("colour_f", 8))).is_greater_equal(8)  # the danger colour shows early in the tell
	print("R36B TABLE\n" + "\n".join(lines))
	# D5: phase 2 only shortens the breath between moves; the gap after a move (punish_f) stays >= the floor
	assert_float(float(RotSerpent.cfg().get("p2_gap_mult", 1.0))).is_between(0.3, 1.0)
	var g: Array = RotSerpent.cfg().get("gap_f", [70, 52]) as Array
	assert_int(roundi(float(g[1]) * float(RotSerpent.cfg().get("p2_gap_mult", 1.0)))).is_greater_equal(20)
	# D1 / D3: 8-14 beads, the bead takes less than the head, the head in its window takes more
	var n: int = int(RotSerpent.cfg().get("segments", 12))
	assert_int(n).is_between(8, 14)
	assert_float(float(RotSerpent.cfg().get("seg_damage_mult", 1.0))).is_less(1.0)
	assert_float(float(RotSerpent.cfg().get("head_exposed_mult", 1.0))).is_greater_equal(1.0)


func test_the_body_follows_the_head_path() -> void:
	await _load()
	_boss.set_state(&"done")  # no AI: this test drives the head
	await _wait(2)
	_boss._reset_trail(Vector2(100.0, 400.0), Vector2.LEFT)
	for i: int in 160:
		_boss._move(Vector2(100.0 + float(i) * 2.0, 400.0), Vector2.RIGHT)
	for i: int in _boss.n_seg:
		var want: Vector2 = Vector2(_boss.head.x - _boss.seg_d[i], 400.0)
		var got: Vector2 = _boss.at_back(_boss.seg_d[i])
		assert_float(absf(got.x - want.x)).override_failure_message("bead %d off its path by %.2f px" % [i, got.x - want.x]).is_less(1.0)
	# a turn: the bead follows the head's own trail, so it passes through where the head went (within a px of the recorded trail)
	for i: int in 60:
		_boss._move(_boss.head + Vector2(0.0, -2.0), Vector2.UP)
	var p: Vector2 = _boss.at_back(_boss.seg_d[_boss.n_seg - 1])
	var near: float = 9999.0
	for q: Vector2 in _boss.trail:
		near = minf(near, q.distance_to(p))
	assert_float(near).is_less(2.5)


func test_nothing_hurts_during_the_erupts_tell() -> void:
	await _load()
	_hero.invulnerable = false
	_hero.global_position = Vector2(320.0, 320.0)
	_boss.gap_f = 0
	_boss.forced_queue.append(&"erupt")
	var tell: int = int(RotSerpent.mv(&"erupt").get("tell_f", 44))
	var hp0: int = _hero.hp
	var tell_start: int = -1
	var hit_at: int = -1
	for f: int in 900:
		await get_tree().physics_frame
		_hero.global_position = Vector2(320.0, 320.0)
		if _boss.state == &"attack" and _boss.attack_id == &"erupt" and _boss.sub == 2 and tell_start < 0:
			tell_start = f
		if _hero.hp < hp0 and hit_at < 0:
			hit_at = f
			break
	assert_int(tell_start).is_greater(0)
	assert_int(hit_at).override_failure_message("the burst never landed on a hero standing at the mark").is_greater(0)
	assert_int(hit_at - tell_start).override_failure_message("hurt %d ticks after the tell began (tell %d)" % [hit_at - tell_start, tell]).is_greater_equal(tell)


func test_head_and_open_wound_hurt_more_than_a_bead() -> void:
	await _load()
	_boss.gap_f = 9999
	_boss.exposed = true
	_boss.wounds_lit = true
	var info: HitInfo = HitInfo.new()
	info.team = &"hero"
	info.damage = 10
	var hp0: int = _boss.health.hp
	_boss._any_gate = -9999
	_boss._part_hit(info, 0)  # the head in its window
	var d_head: int = hp0 - _boss.health.hp
	hp0 = _boss.health.hp
	_boss._seg_gate = -9999
	_boss._any_gate = -9999
	_boss._part_hit(info, 1)  # bead 0 (no wound)
	var d_bead: int = hp0 - _boss.health.hp
	hp0 = _boss.health.hp
	_boss._seg_gate = -9999
	_boss._any_gate = -9999
	_boss._part_hit(info, 2)  # bead 1 carries a wound, lit
	var d_wound: int = hp0 - _boss.health.hp
	assert_int(d_head).is_greater(d_wound)
	assert_int(d_wound).is_equal(10)
	assert_int(d_bead).is_less(d_wound)
	assert_int(d_bead).is_greater_equal(1)

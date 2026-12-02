extends GdUnitTestSuite
## Run 31 lane B (docs/goal31/SAPHEART.md; F2 WORLD > R31 SAPHEART REBUILT, ON): three stages, nine attacks, the heart out of a floor
## jump-attack's reach in stages 1-2 (the ledges are the fight), the sag at 66 %, the tear at 33 %, the seeker bud, the withering ledge,
## the canopy drop; every first-met tell >= 30 ticks; volleys <= 30 % of a stage's weight. OFF = Run 30's fight.

const SCENE: String = "res://rooms/boss/forest_boss.tscn"

var _room: Node2D = null
var _boss: Sapheart = null
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.card_seen = true
	HeroHud.enabled = false
	ForestLevel.said.clear()
	Sapheart.register_f2()
	R35Move.new_road()  # Run 39 P0: approach_seen is a static; a suite that played the approach left it true (shard-1 order leak)
	F2Tunables.set_value(RotSerpent.R36_ROW, false)  # Run 36: the boss room runs the serpent when R36 FOREST BOSS is ON; this suite tests the Sapheart (its OFF side)


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_boss = null
	_hero = null
	ForestHazards.clear(get_tree())
	HeroHud.enabled = true
	GameState.reset()
	R35Move.new_road()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The wide room with the approach skipped: the fight running, nothing queued.
func _load() -> void:
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "SapR31Test"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as Sapheart
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(4)
	_hero.input.enabled = true
	_boss.gap_f = 9999


func _hit(dmg: int) -> void:
	var info: HitInfo = HitInfo.new()
	info.damage = dmg
	info.attacker = _hero
	info.team = &"hero"
	_boss.hurtbox.on_hit.call(info)


func _force(id: StringName) -> void:
	_boss.forced_queue = [id]
	_boss.gap_f = 0
	_boss.last_hit_tick = -9999
	_boss.set_state(&"idle")
	await _wait(1)
	assert_str(String(_boss.attack_id)).is_equal(String(id))


func test_tells_and_volley_share() -> void:
	var d: Dictionary = Sapheart.data()
	for st: int in [1, 2, 3]:
		var total: float = 0.0
		var volley: float = 0.0
		for v: Variant in (d["p%d_moves" % st] as Array):
			var j: Dictionary = Sapheart.move(StringName(String(v)))
			assert_int(int(j.get("tell_f", 0))).override_failure_message("%s tell" % v).is_greater_equal(30)
			total += float(j.get("weight", 1))
			if String(v) in ["rain", "volley", "ring", "spiral"]:
				volley += float(j.get("weight", 1))
		assert_float(volley / total).override_failure_message("stage %d volleys %.2f" % [st, volley / total]).is_less_equal(0.30)
	var n: Dictionary = {}
	for st: int in [1, 2, 3]:
		for v: Variant in (d["p%d_moves" % st] as Array):
			n[String(v)] = true
	assert_int(n.size()).is_between(7, 9)


func test_stage_1_hangs_out_of_floor_reach_and_sways() -> void:
	await _load()
	var xs: Array[float] = []
	for i: int in 400:
		await get_tree().physics_frame
		xs.append(_boss.global_position.x)
	var bottom: float = _boss.global_position.y + _boss.hurtbox.rect.end.y
	assert_float(320.0 - bottom).override_failure_message("body bottom %.0f px over the floor" % (320.0 - bottom)).is_greater_equal(125.0)
	assert_float(264.0 - bottom).override_failure_message("a low ledge reaches it").is_less_equal(90.0)
	assert_float(xs.max() - xs.min()).is_greater(100.0)


func test_sag_at_66_then_stage_2_then_tear_at_33_then_stage_3() -> void:
	await _load()
	var hp: int = _boss.health.max_hp
	HitFeedback.log.clear()
	_hit(int(hp * 0.35))
	assert_str(String(_boss.state)).is_equal("sag")
	var beats: int = 0
	for e: Dictionary in HitFeedback.log:
		if bool(e.get("phase", false)):
			beats += 1
	assert_int(beats).override_failure_message("the blow that crossed 66 % lands with the phase beat").is_equal(1)
	await _wait(int(Sapheart.data()["sag_f"]) + 40)  # (+ the phase beat's freeze)
	assert_int(_boss.stage).is_equal(2)
	_boss.gap_f = 9999
	_hit(int(hp * 0.34))
	assert_str(String(_boss.state)).is_equal("tear")
	await _wait(int(Sapheart.data().get("tear_f", 112)) + 60)  # (+ the snaps' hit-stops)
	assert_int(_boss.stage).is_equal(3)
	assert_int(_boss.phase).is_equal(2)
	assert_array(_boss.r31_log).contains(["sag", "stage:2", "stage:3"])


func test_the_ledge_he_stands_on_withers_then_regrows() -> void:
	await _load()
	_hero.global_position = Vector2(190.0, 264.0)
	await _wait(20)
	assert_bool(_hero.is_on_floor()).is_true()
	await _force(&"wither")
	var j: Dictionary = Sapheart.move(&"wither")
	await _wait(int(j["tell_f"]) + 4)
	assert_int(_boss.wither_i).is_equal(1)
	var cs: CollisionShape2D = _boss.ledge_bodies[1].get_child(0) as CollisionShape2D
	assert_bool(cs.disabled).is_true()
	await _wait(int(j["gone_f"]) + 4)
	assert_bool(cs.disabled).is_false()
	assert_int(_boss.wither_i).is_equal(-1)


func test_the_seeker_bud_flies_at_him_and_one_cut_pops_it() -> void:
	await _load()
	_hero.global_position = Vector2(100.0, 320.0)
	await _force(&"seeker")
	await _wait(int(Sapheart.move(&"seeker")["tell_f"]) + 30)
	var buds: Array[Node] = []
	for n: Node in get_tree().get_nodes_in_group(ForestHazards.GROUP):
		if n is ForestHazards.Bud:
			buds.append(n)
	assert_int(buds.size()).is_equal(1)
	var b: ForestHazards.Bud = buds[0] as ForestHazards.Bud
	assert_bool(b.is_in_group(&"enemies")).is_true()
	var info: HitInfo = HitInfo.new()
	info.damage = 1
	b.hurtbox.on_hit.call(info)
	assert_int(b.popped).is_greater_equal(0)


func test_the_canopy_drop_lands_lies_open_and_rises() -> void:
	await _load()
	_boss.stage = 3
	_boss.phase = 2
	_boss.torn = true
	_hero.global_position = Vector2(100.0, 320.0)
	await _force(&"canopy_drop")
	var j: Dictionary = Sapheart.move(&"canopy_drop")
	await _wait(int(j["tell_f"]) + int(j["fall_f"]) + 30)
	assert_array(_boss.r31_log).contains(["drop"])
	assert_bool(_boss.drop_lying).is_true()
	assert_float(_boss.global_position.y).is_greater(320.0 - 130.0)
	var hp0: int = _boss.health.hp
	_hit(10)
	assert_int(hp0 - _boss.health.hp).is_equal(15)
	await _wait(int(j["lie_f"]) + int(j["rise_f"]))
	assert_bool(_boss.drop_lying).is_false()


func test_off_is_run_30() -> void:
	F2Tunables.set_value(Sapheart.R31_ROW, false)
	await _load()
	assert_int(_boss.health.max_hp).is_equal(200)
	_hit(int(_boss.health.max_hp * 0.35))
	assert_str(String(_boss.state)).is_not_equal("sag")
	assert_int(_boss.stage).is_equal(1)

extends GdUnitTestSuite
## Run 30 F item 3: the Sapheart's two moves that use the wide arena (data "r30_wide"). Fairness: tell >= 30, colour from 8, punish >= 30.
## swing: the heart's pull-back is the tell (nothing hurts before it); it hits a hero standing under the middle of its arc and never one at
## the floor's far end. sweep: it hits a hero standing on the floor and never one on a ledge above it; in phase 2 it comes back the other way.
## The pools: in the wide arena phase 1 holds swing + sweep, and projectile volleys stay <= 40 % of each phase's weight.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _boss: Sapheart
var _hurt_ticks: Array[int] = []


func before_test() -> void:
	GameState.reset()
	F2Tunables.clear_for_test()
	Sapheart.register_f2()
	F2Tunables.set_value(Sapheart.R31_ROW, false)  # Run 31 B: this suite pins Run 30's fight (R31 SAPHEART REBUILT OFF = Run 30)
	HeroHud.card_seen = true
	_hurt_ticks.clear()
	Events.hero_hurt.connect(_on_hurt)


func after_test() -> void:
	if Events.hero_hurt.is_connected(_on_hurt):
		Events.hero_hurt.disconnect(_on_hurt)
	if is_instance_valid(_hero):
		ForestHazards.clear(get_tree())
		MoveKit.drop(_hero)
	_hero = null
	_boss = null
	GameState.reset()
	F2Tunables.clear_for_test()


func _on_hurt(_p: Vector2, _d: int) -> void:
	if _boss != null and is_instance_valid(_boss):
		_hurt_ticks.append(_boss.tick)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The wide arena's numbers, moved down to MoveKit's floor (its y 320 -> FLOOR_Y).
func _setup(hero_x: float) -> void:
	var dy: float = FLOOR_Y - 320.0
	_hero = MoveKit.arena(get_tree(), Vector2(hero_x, FLOOR_Y))
	_boss = Sapheart.new()
	_boss.floor_y = FLOOR_Y
	_boss.bounds = Vector2(-288.0, 928.0)
	_boss.rest = Vector2(320.0, 96.0 + dy)
	_boss.top_y = -180.0 + dy
	_boss.anchors = [Vector2(262.0, -180.0 + dy), Vector2(330.0, -180.0 + dy), Vector2(392.0, -172.0 + dy)]
	_boss.wide = true
	_hero.get_parent().add_child(_boss)
	_boss._pos = _boss.rest
	_boss.intro_f = 1
	_boss.opening_left.clear()
	_boss.gap_f = 9999
	await _wait(4)
	_boss.gap_f = 9999


## Plays move `id` to its end with the hero held at `at`; returns the hurt ticks relative to the move's start.
func _play(id: StringName, at: Vector2) -> Array[int]:
	_hurt_ticks.clear()
	_boss.forced_queue = [id]
	_boss.gap_f = 0
	_boss.last_hit_tick = -9999
	_boss.set_state(&"idle")
	await _wait(1)
	var start: int = int(_boss.move_log[_boss.move_log.size() - 1]["start"])
	for i: int in 600:
		_hero.global_position = at
		_hero.velocity = Vector2.ZERO
		await get_tree().physics_frame
		if _boss.state == &"idle":
			break
	var rel: Array[int] = []
	for t: int in _hurt_ticks:
		rel.append(t - start)
	return rel


func test_the_moves_keep_the_fairness_numbers() -> void:
	for id: StringName in [&"swing", &"sweep"]:
		var j: Dictionary = Sapheart.move(id)
		assert_int(int(j["tell_f"])).is_greater_equal(30)
		assert_int(int(j["colour_f"])).is_greater_equal(8)
		assert_int(int(j["punish_f"])).is_greater_equal(30)


func test_swing_hits_the_middle_and_spares_the_far_floor() -> void:
	await _setup(320.0)
	var mid: Array[int] = await _play(&"swing", Vector2(320.0, FLOOR_Y))
	assert_int(mid.size()).override_failure_message("standing under the arc's bottom: hit").is_greater(0)
	assert_int(mid.min()).override_failure_message("never before its tell").is_greater_equal(int(Sapheart.move(&"swing")["tell_f"]))
	var far: Array[int] = await _play(&"swing", Vector2(-240.0, FLOOR_Y))
	assert_int(far.size()).override_failure_message("the floor's far end is safe: %s" % [far]).is_equal(0)


func test_sweep_hits_the_floor_and_spares_a_ledge() -> void:
	await _setup(500.0)
	var floor_hits: Array[int] = await _play(&"sweep", Vector2(500.0, FLOOR_Y))
	assert_int(floor_hits.size()).is_greater(0)
	assert_int(floor_hits.min()).is_greater_equal(int(Sapheart.move(&"sweep")["tell_f"]))
	var ledge: Array[int] = await _play(&"sweep", Vector2(500.0, FLOOR_Y - 56.0))
	assert_int(ledge.size()).override_failure_message("on a ledge 56 px up: safe").is_equal(0)


func test_pools_keep_volleys_at_most_40_percent() -> void:
	var d: Dictionary = Sapheart.data()
	var proj: Array[String] = ["volley", "ring", "rain", "spiral"]
	for ph: int in [1, 2]:
		var pool: Array = (d.get("p1_moves" if ph == 1 else "p2_moves", []) as Array).duplicate()
		pool.append_array((d.get("r30_wide", {}) as Dictionary).get("p1_add" if ph == 1 else "p2_add", []) as Array)
		var tot: float = 0.0
		var pr: float = 0.0
		for id: Variant in pool:
			var w: float = float(Sapheart.move(StringName(String(id))).get("weight", 1))
			tot += w
			if proj.has(String(id)):
				pr += w
		assert_float(pr / tot).override_failure_message("phase %d volleys %.2f" % [ph, pr / tot]).is_less_equal(0.4)
	assert_bool((d["r30_wide"]["p1_add"] as Array).has("swing")).is_true()

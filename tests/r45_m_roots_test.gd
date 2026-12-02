extends GdUnitTestSuite
## Run 45 lane M (GG 22 Nov: "the tree stump ... there need to be some more challenging and have effects"): the Mawroot's second move, the ROW OF ROOT SPIKES (game/enemies/forest/root_spikes.gd).
##   * a row of 4 spikes erupts one after another along the floor, warn_f ticks after it is raised, gap_f apart; the path is shown first (a solid bar, no dots) for the whole warn;
##   * each spike hurts a hero standing in it while it is up (1 damage, red), once; a hero past the last spike, or in the air above it, is untouched (the dodge: step out, jump, dash);
##   * the stump (F2 R45 REAL ATTACKS ON) uses it only from its second bite on and only on a hero beyond its bite's reach (76-190 px); OFF it never does.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	R45mAttacks.register_f2()
	HeroHud.enabled = false
	Kit.force_active = 1
	Kit.reset_story()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	Kit.force_active = -1
	Kit.leave()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _tick(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _arena() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")


func test_the_row_erupts_in_order_and_a_hero_standing_in_a_spike_is_hit_once_a_hero_past_the_row_is_not() -> void:
	_arena()
	_hero.global_position = Vector2(92.0 * 1.0, FLOOR_Y)  # standing where the second spike will be (the stump faces right at x 0)
	var r: RootSpikes = RootSpikes.spawn(_hero.get_parent(), Vector2(0.0, FLOOR_Y), 1, {"xs": [62, 92, 122, 152], "warn_f": 20, "gap_f": 8, "active_f": 14}, null)
	_made.append(r)
	var hp0: int = _hero.hp
	var order: Array[int] = []
	var last: int = 0
	for i: int in 80:
		await _tick(1)
		_hero.global_position = Vector2(92.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if r.erupted != last:
			order.append(r.age)
			last = r.erupted
	assert_int(order.size()).override_failure_message("all 4 spikes erupted").is_equal(4)
	assert_int(order[0]).override_failure_message("the first spike erupts at the end of the warn").is_equal(20)
	assert_int(order[1] - order[0]).is_equal(8)
	assert_int(order[3] - order[2]).is_equal(8)
	assert_int(hp0 - _hero.hp).override_failure_message("standing in the 2nd spike costs exactly one hit").is_equal(1)
	assert_int(r.hits).is_equal(1)


func test_a_hero_past_the_last_spike_or_in_the_air_above_it_is_untouched() -> void:
	_arena()
	_hero.invulnerable = false
	var r: RootSpikes = RootSpikes.spawn(_hero.get_parent(), Vector2(0.0, FLOOR_Y), 1, {"xs": [62, 92, 122, 152], "warn_f": 20, "gap_f": 8, "active_f": 14}, null)
	_made.append(r)
	var hp0: int = _hero.hp
	for i: int in 70:
		await _tick(1)
		_hero.global_position = Vector2(190.0, FLOOR_Y)  # past the row
		_hero.velocity = Vector2.ZERO
	assert_int(_hero.hp).override_failure_message("a hero past the last spike (x 152 + 7) is safe").is_equal(hp0)
	var r2: RootSpikes = RootSpikes.spawn(_hero.get_parent(), Vector2(0.0, FLOOR_Y), 1, {"xs": [62, 92, 122, 152], "warn_f": 20, "gap_f": 8, "active_f": 14}, null)
	_made.append(r2)
	for i: int in 70:
		await _tick(1)
		_hero.global_position = Vector2(122.0, FLOOR_Y - 60.0)  # above the third spike's 44 px height (a jump)
		_hero.velocity = Vector2.ZERO
	assert_int(_hero.hp).override_failure_message("a hero 60 px up over a spike (a jump) is safe").is_equal(hp0)


func test_the_path_is_shown_as_a_solid_bar_for_the_whole_warn() -> void:
	_arena()
	var r: RootSpikes = RootSpikes.spawn(_hero.get_parent(), Vector2(0.0, FLOOR_Y), 1, {"xs": [62, 92, 122, 152], "warn_f": 30, "gap_f": 8, "active_f": 14}, null)
	_made.append(r)
	await _tick(10)
	assert_bool(r.age < r.warn_f and r.is_inside_tree()).override_failure_message("the row is still warning").is_true()
	assert_int(r.erupted).override_failure_message("nothing is dangerous during the warn").is_equal(0)


func test_off_the_stump_never_raises_roots_and_on_it_does_after_two_bites() -> void:
	F2Tunables.set_value(R45mAttacks.ROW, false)  # Run 45: the row is ON by default now; this test pins the OFF side
	_arena()
	_hero.invulnerable = true
	var m: Mawroot = (load("res://game/enemies/forest/mawroot.tscn") as PackedScene).instantiate() as Mawroot
	m.position = Vector2(30.0, FLOOR_Y)
	_hero.get_parent().add_child(m)
	_made.append(m)
	await _tick(2)
	assert_bool(m.r45_on).is_false()
	m.bites = 5
	for i: int in 240:
		await _tick(1)
		_hero.global_position = Vector2(-120.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		m.facing = -1
	assert_int(m.roots).override_failure_message("OFF = Run 44: the Mawroot has no root-spike row").is_equal(0)
	F2Tunables.set_value(R45mAttacks.ROW, true)
	var m2: Mawroot = (load("res://game/enemies/forest/mawroot.tscn") as PackedScene).instantiate() as Mawroot
	m2.position = Vector2(30.0, FLOOR_Y)
	_hero.get_parent().add_child(m2)
	_made.append(m2)
	await _tick(2)
	assert_bool(m2.r45_on).is_true()
	m2.sniff_f = 99  # no sniff in the probe
	var first: bool = true
	for i: int in 260:
		await _tick(1)
		_hero.global_position = Vector2(m2.global_position.x - 120.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if first:
			assert_int(m2.roots).override_failure_message("a fresh stump with 0 bites does not raise the row first").is_equal(0)
			first = false
	assert_int(m2.roots).override_failure_message("before two bites there is no row").is_equal(0)
	m2.bites = 2
	for i: int in 300:
		await _tick(1)
		_hero.global_position = Vector2(m2.global_position.x - 120.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if m2.roots > 0:
			break
	assert_int(m2.roots).override_failure_message("ON, after two bites, a hero 120 px away gets the row").is_greater_equal(1)

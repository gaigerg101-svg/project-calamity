extends GdUnitTestSuite
## Run 55 lane N: the Rime Cantor (docs/goal54/ENEMY_ATTACKS.md "Run 55"; game/enemies/r55/rime_cantor_r55.gd, data/enemies/r55/cantor_r55.json;
## art assets/enemies/cantor_r55 from tools/r55n/cantor55.py). Role gap 2: the slow GOLD shot outside the Forest.
##   * the mote: the tell is >= 30 ticks and GOLD from gold_from_f to its end (neutral before); one GoldSeed leaves on the strike, it is slow
##     (>= 100 ticks on its way), one in flight at a time;
##   * a REAL parry (F pressed as the mote reaches him) sends it home: it hits the Cantor and the Cantor is staggered and OPEN (RULES_E E1);
##   * the hook: red, only close (< hook_px);
##   * the Hall: row OFF = no N key (Run 54's Hall), row ON = N spawns it; never in the finale or the showcase route.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const SCENE: String = "res://game/enemies/r55/rime_cantor_r55.tscn"
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	R54Scope.force = -1
	R55Scope.force = 0
	Kit.force_active = 0


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
		if is_instance_valid(n):
			n.free()
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R54Scope.force = -1
	R55Scope.force = -1
	Kit.force_active = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(dx: float) -> RimeCantor:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: RimeCantor = (load(SCENE) as PackedScene).instantiate() as RimeCantor
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func _seed() -> GoldSeed:
	for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
		if n is GoldSeed and is_instance_valid(n):
			return n as GoldSeed
	return null


func test_the_mote_is_gold_from_tick_12_slow_and_one_at_a_time() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = _place(170.0)
	await _wait(3)
	_hero.invulnerable = true
	var kinds_before: Array = []
	var kinds_after: Array = []
	var seen_flight: int = -1
	var most_seeds: int = 0
	for _i: int in 260:
		_hero.global_position.x = 0.0
		_hero.velocity.x = 0.0
		if c.state == &"tell" and c.atk_id == &"mote":
			(kinds_after if c.state_f >= int(c.data.get("gold_from_f", 12)) else kinds_before).append(String(c.tell_kind_now()))
		var s: GoldSeed = _seed()
		if s != null and seen_flight < 0:
			seen_flight = s.flight_f  # read now: the mote frees itself when it lands
		most_seeds = maxi(most_seeds, get_tree().get_nodes_in_group(GoldSeed.GROUP).size())
		await _wait(1)
	assert_int(int(c.attack_data(&"mote").get("tell_f", 0))).is_greater_equal(30)
	assert_bool(kinds_after.size() > 0 and kinds_after.all(func(k: String) -> bool: return k == "gold")).override_failure_message("gold from tick 12: %s" % [kinds_after]).is_true()
	assert_bool(kinds_before.all(func(k: String) -> bool: return k == "")).override_failure_message("no colour before tick 12: %s" % [kinds_before]).is_true()
	assert_int(seen_flight).override_failure_message("a gold mote left the lantern, slow: >= 100 ticks on its way").is_greater_equal(100)
	assert_int(most_seeds).override_failure_message("one mote in flight at a time").is_equal(1)
	assert_int(c.mote_count).is_greater_equal(1)


func test_a_real_parry_sends_the_mote_home_and_opens_the_cantor() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = _place(170.0)
	await _wait(3)
	_hero.hp = _hero.max_hp
	_hero.invulnerable = false
	var pressed: bool = false
	var hp0: int = c.health.hp if c.health != null else 0
	for _i: int in 420:
		_hero.global_position.x = 0.0
		_hero.velocity.x = 0.0
		var s: GoldSeed = _seed()
		if s != null and not pressed and not s.parried and s.global_position.distance_to(_hero.global_position + Vector2(0, -16)) < 14.0:
			Input.action_press(&"parry")  # F as the mote reaches him
			pressed = true
		elif pressed and Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if c.returned > 0:
			break
		await _wait(1)
	Input.action_release(&"parry")
	assert_bool(pressed).override_failure_message("the mote reached him").is_true()
	assert_int(c.returned).override_failure_message("the parried mote flew home").is_equal(1)
	assert_int(_hero.hp).override_failure_message("a parried mote costs nothing").is_equal(_hero.max_hp)
	assert_bool(c.health.hp < hp0 or c.dead).override_failure_message("the mote hit the Cantor").is_true()
	assert_str(String(c.state)).is_equal("stagger")
	assert_bool(R54EnemyGold.is_open(c)).override_failure_message("open x3 (RULES_E E1)").is_true()


func test_the_hook_is_red_and_only_close() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = _place(40.0)
	await _wait(3)
	_hero.invulnerable = true
	var first: StringName = &""
	for _i: int in 120:
		_hero.global_position.x = 0.0
		if c.state == &"tell" and first == &"":
			first = c.atk_id
		if c.state == &"tell" and c.atk_id == &"hook" and c.state_f == 4:
			assert_str(String(c.tell_kind_now())).is_equal("red")
		await _wait(1)
	assert_str(String(first)).override_failure_message("close in, it hooks").is_equal("hook")
	assert_int(int(c.attack_data(&"hook").get("tell_f", 0))).is_greater_equal(30)
	assert_str(String(c.attack_data(&"hook").get("tell", ""))).is_equal("red")


func test_the_hall_row_off_has_no_cantor_row_on_spawns_it_never_the_finale() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, false)
	assert_str(String(R55Hall.kind_for_key(KEY_N))).is_equal("")
	var hall: Node = (load("res://rooms/enemies/enemy_hall.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(hall)
	_made.append(hall)
	await _wait(2)
	assert_bool(hall.call("spawn_enemy", &"cantor_r55", 300.0) == null).override_failure_message("OFF: no cantor").is_true()
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	assert_str(String(R55Hall.kind_for_key(KEY_N))).is_equal("cantor_r55")
	assert_bool(hall.call("spawn_enemy", &"cantor_r55", 300.0) is RimeCantor).override_failure_message("ON: N spawns the Rime Cantor").is_true()
	for place: int in [3, 4]:
		R55Scope.force = place
		assert_str(R55Hall.scene(&"cantor_r55")).is_equal("")


func test_never_a_point_blank_mote_inside_its_hook_reach_it_swaps_to_the_hook() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = _place(170.0)
	await _wait(3)
	_hero.invulnerable = true
	c.cooldown_f = 0
	c.begin_attack(&"mote")
	await _wait(14)  # its gold is showing
	_hero.global_position = Vector2(c.global_position.x - 30.0, FLOOR_Y)  # he rushes inside its hook reach
	_hero.velocity = Vector2.ZERO
	var swapped: bool = false
	for _i: int in 40:
		_hero.global_position.x = c.global_position.x - 30.0
		if c.state == &"tell" and c.atk_id == &"hook":
			swapped = true
		await _wait(1)
	assert_bool(swapped).override_failure_message("inside 48 px it swaps the mote for the red hook").is_true()
	assert_int(get_tree().get_nodes_in_group(GoldSeed.GROUP).size()).override_failure_message("no mote was loosed point-blank").is_equal(0)


func test_its_mote_goes_with_it_when_it_is_freed() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = _place(170.0)
	await _wait(3)
	_hero.invulnerable = true
	c.cooldown_f = 0
	c.begin_attack(&"mote")
	for _i: int in 60:
		_hero.global_position.x = 0.0
		await _wait(1)
	assert_int(get_tree().get_nodes_in_group(GoldSeed.GROUP).size()).override_failure_message("a mote in flight").is_equal(1)
	_made.erase(c)
	c.free()
	await _wait(2)
	assert_int(get_tree().get_nodes_in_group(GoldSeed.GROUP).size()).override_failure_message("its mote went with it (a freed owner errored every tick)").is_equal(0)

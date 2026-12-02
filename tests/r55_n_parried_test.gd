extends GdUnitTestSuite
## Run 55 lane N: the parry's payoff reads: a REAL parry of the Fencer's gold finisher, and the Cantor's own gold mote parried home, put each
## in a stagger whose first ticks show its drawn "parried" clip (N23 c1 / N24 c5); a stagger nobody parried (a poise break) shows its hurt.

const FLOOR_Y: float = MoveKit.FLOOR_Y
var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r54()
	F2Tunables.register_r55()
	HeroHud.enabled = false
	R55Scope.force = 0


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
	R55Scope.force = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _place(path: String, dx: float) -> IchorEnemy:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	var e: IchorEnemy = (load(path) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(dx, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	for _i: int in 150:
		if e.state != &"spawn":
			break
		await _wait(1)
	return e


func test_the_fencers_parried_finisher_shows_its_parried_drawing() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var f: RimeFencer = await _place("res://game/enemies/r54/rime_fencer_r54.tscn", 40.0) as RimeFencer
	assert_bool(f.art.has_clip(&"parried")).is_true()
	f.cooldown_f = 100000
	_hero.invulnerable = true
	f.facing = -1
	f.begin_attack(&"finisher")
	var tf: int = int(f.attack_data(&"finisher").get("tell_f", 30))
	var seen: bool = false
	for _i: int in 120:
		_hero.global_position = Vector2(f.global_position.x - 30.0, FLOOR_Y)
		_hero.invulnerable = false
		if f.state == &"tell" and f.state_f == tf - 4:
			Input.action_press(&"parry")
		elif Input.is_action_pressed(&"parry") and f.state != &"tell":
			Input.action_release(&"parry")
		if f.state == &"stagger" and f.clip == &"parried":
			seen = true
			break
		await _wait(1)
	Input.action_release(&"parry")
	assert_int(f.parried_count).override_failure_message("the gold finisher was parried with F").is_equal(1)
	assert_bool(seen).override_failure_message("its stagger opens on the drawn parried clip").is_true()


func test_the_cantors_mote_parried_home_shows_its_parried_drawing() -> void:
	F2Tunables.set_value(F2Tunables.R55_NEW_ENEMIES, true)
	var c: RimeCantor = await _place("res://game/enemies/r55/rime_cantor_r55.tscn", 170.0) as RimeCantor
	assert_bool(c.art.has_clip(&"parried")).is_true()
	_hero.hp = _hero.max_hp
	var pressed: bool = false
	var seen: bool = false
	for _i: int in 420:
		_hero.global_position.x = 0.0
		_hero.velocity.x = 0.0
		for n: Node in get_tree().get_nodes_in_group(GoldSeed.GROUP):
			var s: GoldSeed = n as GoldSeed
			if s != null and not pressed and not s.parried and s.global_position.distance_to(_hero.global_position + Vector2(0, -16)) < 14.0:
				Input.action_press(&"parry")
				pressed = true
		if pressed and Input.is_action_pressed(&"parry") and c.returned == 0:
			pass
		elif Input.is_action_pressed(&"parry"):
			Input.action_release(&"parry")
		if c.state == &"stagger" and c.clip == &"parried":
			seen = true
			break
		await _wait(1)
	Input.action_release(&"parry")
	assert_int(c.returned).override_failure_message("the mote came home").is_equal(1)
	assert_bool(seen).override_failure_message("its stagger opens on the drawn parried clip").is_true()

extends GdUnitTestSuite
## Run 63 lane K (FEEL > R63 COMBAT: C1 pace + enemy HP by area, C2 the bar, C5 the hurt slow). Every case pins the row on its side.
##   OFF: an enemy's HP is its JSON hp, the pace factor is 1.0, no bar node, the hurt slow is 1.0 (Run 62 exactly).
##   ON: HP x R63 ENEMY HP (X) 1.5 x its area's step (forest 0.85, deep 0.95, snow 1.0, wasteland 1.15), never below the JSON hp, x1.0 outside a
##   route room; attacks x0.94, parry and its catch x1.0; a bar under the enemy, hidden until hurt, shown after a blow, gone 120 ticks after the
##   last; his run speed x0.85 after a hit until the stagger + 0.5 s, never in a dash.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const TROOPER: String = "res://game/enemies/wasteland/trooper.tscn"

var _made: Array[Node] = []
var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R63Combat.hurt_slow_until = -1


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R63Combat.hurt_slow_until = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _row(on: bool) -> void:
	F2Tunables.set_value(R63Scope.ROW_COMBAT, on)


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


## A stand-in room: a Node2D whose scene file is `room_path`, in the tree, with a trooper under it.
func _enemy_in(room_path: String) -> IchorEnemy:
	var room: Node2D = Node2D.new()
	room.scene_file_path = room_path
	get_tree().root.add_child(room)
	_made.append(room)
	var e: IchorEnemy = (load(TROOPER) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(400.0, FLOOR_Y)
	room.add_child(e)
	return e


func test_off_is_run_62() -> void:
	_row(false)
	var e: IchorEnemy = _enemy_in("res://rooms/wasteland/place44.tscn")
	await _wait(2)
	assert_int(e.health.max_hp).is_equal(int(e.data.get("hp", 10)))
	assert_object(e.get_node_or_null(^"R63Bar")).is_null()
	var d: AttackData = AttackData.new()
	d.input_kind = &"attack"
	assert_float(R63Combat.attack_pace(d)).is_equal(1.0)
	R63Combat.on_hero_hurt(20)
	assert_float(R63Combat.hurt_slow_mult()).is_equal(1.0)


func test_on_hp_climbs_by_area_and_never_outside_the_route() -> void:
	_row(true)
	var cases: Array[Array] = [["res://rooms/forest/forest.tscn", 1.0], ["res://rooms/forest/deep.tscn", 1.05], ["res://rooms/snow/trail.tscn", 1.1],
		["res://rooms/wasteland/place44.tscn", 1.15]]
	var last: int = 0
	for c: Array in cases:
		var e: IchorEnemy = _enemy_in(String(c[0]))
		await _wait(1)
		var base: int = int(e.data.get("hp", 10))
		assert_int(e.health.max_hp).override_failure_message("%s: %d" % [c[0], e.health.max_hp]).is_equal(roundi(float(base) * 1.3 * float(c[1])))
		assert_int(e.health.hp).is_equal(e.health.max_hp)
		assert_int(e.health.max_hp).is_greater_equal(last)
		last = e.health.max_hp
	var hall: IchorEnemy = _enemy_in("res://rooms/trials/trials.tscn")
	await _wait(1)
	assert_int(hall.health.max_hp).is_equal(int(hall.data.get("hp", 10)))


func test_on_a_window_kind_keeps_its_hp() -> void:
	_row(true)
	var room: Node2D = Node2D.new()
	room.scene_file_path = "res://rooms/snow/ridge.tscn"
	get_tree().root.add_child(room)
	_made.append(room)
	var e: IchorEnemy = (load("res://game/enemies/snow/cairn_warden.tscn") as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(400.0, FLOOR_Y)
	room.add_child(e)
	await _wait(1)
	assert_int(e.health.max_hp).override_failure_message("the Warden's fight is its open window").is_equal(int(e.data.get("hp", 20)))


func test_on_pace_slows_attacks_not_the_parry() -> void:
	_row(true)
	var d: AttackData = AttackData.new()
	for k: StringName in [&"attack", &"shot", &"special", &"up_attack"]:
		d.input_kind = k
		assert_float(R63Combat.attack_pace(d)).is_equal_approx(0.94, 0.001)
	for k2: StringName in [&"parry", &"parry_catch"]:
		d.input_kind = k2
		assert_float(R63Combat.attack_pace(d)).is_equal(1.0)


func test_on_bar_shows_once_hurt_and_goes_two_seconds_after() -> void:
	_row(true)
	var e: IchorEnemy = _enemy_in("res://rooms/wasteland/place44.tscn")
	await _wait(2)
	var bar: R63EnemyBar = e.get_node_or_null(^"R63Bar") as R63EnemyBar
	assert_object(bar).is_not_null()
	assert_bool(bar.visible).is_false()
	e.health.take(3)
	await _wait(2)
	assert_bool(bar.visible).is_true()
	assert_bool(bar.global_position == bar.global_position.round()).is_true()
	assert_int(bar.fill_px()).is_less(bar._w)
	assert_float(bar.global_position.y).is_less(e.global_position.y + e.hurtbox.rect.position.y)
	await _wait(125)
	assert_bool(bar.visible).is_false()


func test_on_hurt_slow_after_the_stagger_never_in_a_dash() -> void:
	_row(true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(2)
	var full: float = _hero.run_speed()
	R63Combat.on_hero_hurt(20)
	assert_int(R63Combat.hurt_slow_until).is_equal(Engine.get_physics_frames() + 20 + 30)
	assert_float(_hero.run_speed()).is_equal_approx(full * 0.85, 0.01)
	_hero.state = &"dash"
	assert_float(_hero.run_speed()).is_equal_approx(full, 0.01)
	_hero.state = &"idle"
	await _wait(52)
	assert_float(_hero.run_speed()).is_equal_approx(full, 0.01)

extends GdUnitTestSuite
## Run 64 lane B, P5 (BOSSES > R64 CONTACT, `r64_contact`; GG 2 Dec 07:56 + live 09:0x "all the bosses need a constant active hitbox"): the shared rule
## R64Contact on the Rot Serpent. Both sides pinned (R64Contact.force; R63BBoss on: the shipped serpent).
##   * OFF: Run 63's push-only serpent: a hero standing in the body loses nothing to the body (no R64 touch);
##   * ON: standing in the body costs 1 at once, then 60 ticks of grace to everything (no second loss inside them), the body is drawn rimmed (edge 2)
##     on every part above the floor; health x hp_mult.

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
	F2Tunables.set_value(RotSerpent.R36_ROW, true)
	F2Tunables.set_value(RotSerpent.TUBE_ROW, true)
	RotSerpent._d36 = {}
	R63BBoss._d = {}
	R64Contact._d = {}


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
	R63BBoss.force = -1
	R63BBoss.serpent_force = -1
	R64Contact.force = -1


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _load(r64: int) -> void:
	R63BBoss.force = 1
	R63BBoss.serpent_force = 1
	R64Contact.force = r64
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "R64BContactTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as RotSerpent
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_hero.input.set_lock(&"sapheart_approach", false)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(6)


## Step him into the first part of the body above the floor; returns false when none shows.
func _step_in() -> bool:
	var parts: Array[Rect2] = _boss.r64_parts()
	if parts.is_empty():
		return false
	var hr: Rect2 = R64Contact.hero_rect(_hero)
	_hero.global_position += parts[0].get_center() - hr.get_center()
	_hero.velocity = Vector2.ZERO
	return true


func test_off_is_run63() -> void:
	await _load(0)
	_boss.gap_f = 9999  # it only swims
	_hero.max_hp = 99
	_hero.hp = 99
	for _i: int in 400:
		await get_tree().physics_frame
		_step_in()
	assert_int(_boss.r64.touches).is_equal(0)


func test_on_touch_costs_one_then_grace() -> void:
	await _load(1)
	_boss.gap_f = 9999
	_hero.max_hp = 99
	_hero.hp = 99
	var f: int = 0
	while _boss.r64.touches == 0 and f < 900:
		await get_tree().physics_frame
		f += 1
		if not _hero.invulnerable:
			_step_in()
	assert_int(_boss.r64.touches).is_greater_equal(1)
	assert_int(_hero.hp).is_equal(98)
	assert_bool(_hero.invulnerable).is_true()
	var t0: int = _hero.tick
	assert_int(_hero._hurt_safe_until - t0).is_greater_equal(58)
	# inside the grace: stepped back in every tick, nothing more is lost
	var hp1: int = _hero.hp
	for _i: int in 55:
		await get_tree().physics_frame
		_step_in()
	assert_int(_hero.hp).is_equal(hp1)
	assert_int(_boss.r64.touches).is_equal(1)
	# every part above the floor is rimmed (solid) with the row ON
	for i: int in _boss.n_seg:
		if _boss.r63_start[i] >= 0:
			assert_int(_boss.r63_edge(i)).is_equal(2)


func test_on_health_reads_hp_mult() -> void:
	await _load(1)
	var want: int = roundi(float(R63BBoss.part("serpent").get("hp", 330)) * float(R64Contact.cfg(&"rot_serpent").get("hp_mult", 1.0)))
	assert_int(_boss.health.max_hp).is_equal(want)

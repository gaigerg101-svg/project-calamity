extends GdUnitTestSuite
## Run 63 lane B, B1 (BOSSES > R63 FOREST + SNOW BOSS, `r63_boss_fs`): the Rot Serpent's body hurts on touch, by hump, behind its crimson edge.
##   * row OFF: no hump clock, no edge, no contact log: today's serpent (its health 330, the old strike drawing pick);
##   * row ON: its health from data/bosses/r63_bosses.json; a hump's beads show a dithered edge (1) from the head's rise, a solid one (2) and hurt only
##     after arm_f (>= 30) ticks; a hero placed in an armed hump loses HP, and the log's edge_f is >= 30 (claim 3's "edge shown before the touch").
## The row is pinned on both sides in every case (R63BBoss.force).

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


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _load(row: int) -> void:
	R63BBoss.force = row
	R63BBoss.serpent_force = row
	_room = (load(SCENE) as PackedScene).instantiate() as Node2D
	_room.name = "R63BSerpentBodyTest"
	get_tree().root.add_child(_room)
	_boss = _room.get(&"boss") as RotSerpent
	_hero = _room.get(&"hero") as Hero
	_room.set(&"approach_f", -1)
	_hero.input.set_lock(&"sapheart_approach", false)
	_boss.intro_f = 1
	_boss.opening_left.clear()
	await _wait(6)


func test_row_off_is_today() -> void:
	await _load(0)
	assert_int(_boss.health.max_hp).is_equal(330)
	_boss.gap_f = 9999  # it only swims
	_hero.max_hp = 99
	_hero.hp = 99
	for _i: int in 400:
		await get_tree().physics_frame
		_hero.global_position = Vector2(_boss.seg_pos[3].x, _boss.floor_y)  # stand IN the body
	assert_int(_boss.r63_contact_log.size()).is_equal(0)
	for i: int in _boss.n_seg:
		assert_int(_boss.r63_edge(i)).is_equal(0)


## The shipped mode (the lead's final call, 04:50): push only: the body is solid (he is pushed out to the open side) and costs nothing.
func test_row_on_push_only_pushes_and_never_hurts() -> void:
	R63BBoss.cfg()
	(R63BBoss._d["serpent"] as Dictionary)["touch_mode"] = "push_only"
	await _load(1)
	_boss.gap_f = 9999
	_hero.max_hp = 99
	_hero.hp = 99
	for _i: int in 600:
		await get_tree().physics_frame
		for i: int in _boss.n_seg:
			if _boss.r63_armed(i) and _boss.seg_pos[i].y > _boss.floor_y - 30.0:
				_hero.global_position = Vector2(_boss.seg_pos[i].x, _boss.floor_y)
				break
	assert_int(_boss.r63_pushes).is_greater(0)
	assert_int(_boss.r63_contact_log.size()).is_equal(0)
	assert_int(_hero.hp).is_equal(99)


func test_row_on_hump_arms_late_and_hurts() -> void:
	R63BBoss.cfg()
	(R63BBoss._d["serpent"] as Dictionary)["touch_mode"] = "any"  # the hero is PLACED in the body here (no walk): every touch costs
	await _load(1)
	assert_int(_boss.health.max_hp).is_equal(int(R63BBoss.part("serpent").get("hp", 0)))
	assert_int(_boss.r63_arm_f()).is_greater_equal(30)
	_boss.gap_f = 9999
	_hero.max_hp = 99
	_hero.hp = 99
	var saw_dither: bool = false
	var saw_solid: bool = false
	for _i: int in 600:
		await get_tree().physics_frame
		for i: int in _boss.n_seg:
			var e: int = _boss.r63_edge(i)
			if e == 1:
				saw_dither = true
			elif e == 2:
				saw_solid = true
				assert_int(_boss.tick - _boss.r63_start[i]).is_greater_equal(_boss.r63_arm_f())
		var armed: int = -1
		for i: int in _boss.n_seg:
			if _boss.r63_armed(i) and _boss.seg_pos[i].y > _boss.floor_y - 30.0:
				armed = i
				break
		if armed >= 0:
			_hero.global_position = Vector2(_boss.seg_pos[armed].x, _boss.floor_y)
	assert_bool(saw_dither).is_true()
	assert_bool(saw_solid).is_true()
	assert_int(_boss.r63_contact_log.size()).is_greater(0)
	assert_int(_hero.hp).is_less(99)
	for c: Dictionary in _boss.r63_contact_log:
		assert_int(int(c["edge_f"])).is_greater_equal(30)

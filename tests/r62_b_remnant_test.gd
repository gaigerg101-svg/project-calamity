extends GdUnitTestSuite
## Run 62 lane B (BOSSES > R62 BOSS ENDS, R62Scope.boss_ends()): at the end of a route boss's death (BossDeath "gone") one drawn remnant is left
## where its body was: bottom centre on the first floor below, sunk 2 px, behind the hero (z -1), no collision, flipped with its facing. The Rot
## Serpent leaves its own husk (none). OFF (pinned too): nothing. The art is D's (art/bosses/r62/remnant_<kind>.png).

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero
var _boss: Node2D


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R62Scope.register_f2()
	BossDeath.register_f2()
	R62BRemnant.placed.clear()
	BossDeath.log.clear()


func after_test() -> void:
	BossDeath.release_all()
	if is_instance_valid(_boss):
		_boss.free()
	_boss = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R62BRemnant.placed.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _arena(row_on: bool, boss_at: Vector2) -> void:
	F2Tunables.set_value(R62Scope.ROW_BOSS_ENDS, row_on)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	_boss = Node2D.new()
	_boss.name = "FakeBoss"
	_hero.get_parent().add_child(_boss)
	_boss.global_position = boss_at
	for i: int in 2:
		await get_tree().physics_frame


func _remnants() -> Array[Node]:
	var out: Array[Node] = []
	for c: Node in _hero.get_parent().get_children():
		if c.name.begins_with(R62BRemnant.NODE_NAME):
			out.append(c)
	return out


func test_the_art_is_there() -> void:
	for k: StringName in R62BRemnant.ART.keys():
		assert_bool(ResourceLoader.exists(String(R62BRemnant.ART[k]))).override_failure_message("missing %s (D's art)" % String(R62BRemnant.ART[k])).is_true()


func test_on_a_remnant_lies_on_the_floor_below_where_it_died() -> void:
	await _arena(true, Vector2(300.0, FLOOR_Y - 150.0))
	var s: Sprite2D = R62BRemnant.place(_boss, &"r59_boss")
	assert_object(s).override_failure_message("ON: no remnant").is_not_null()
	assert_float(s.global_position.x).is_equal(300.0)
	assert_float(s.global_position.y).override_failure_message("bottom on the floor, sunk 2 px").is_equal(FLOOR_Y + R62BRemnant.SINK_PX)
	assert_float(s.offset.y).is_equal(-float(s.texture.get_height()))
	assert_int(s.z_index).is_equal(-1)
	assert_int(s.get_child_count()).override_failure_message("no collision, nothing in the walk line").is_equal(0)


func test_on_it_faces_the_way_the_boss_faced() -> void:
	await _arena(true, Vector2(300.0, FLOOR_Y - 10.0))
	var gd: GDScript = GDScript.new()
	gd.source_code = "extends Node2D\nvar facing: int = -1\n"  # a boss that faces left (every route boss carries `facing` or `facing_f`)
	gd.reload()
	_boss.set_script(gd)
	var s: Sprite2D = R62BRemnant.place(_boss, &"r59_boss")
	assert_object(s).is_not_null()
	assert_bool(s.flip_h).is_true()


func test_on_a_remnant_by_a_wall_stands_clear_of_it() -> void:
	await _arena(true, Vector2(610.0, FLOOR_Y - 40.0))
	MoveKit.box(_hero.get_parent(), Rect2(620.0, FLOOR_Y - 300.0, 200.0, 300.0))  # a wall whose face is at x 620: the boss died 10 px from it
	await get_tree().physics_frame
	var s: Sprite2D = R62BRemnant.place(_boss, &"r59_boss")
	assert_object(s).is_not_null()
	var half: float = floorf(float(s.texture.get_width()) * 0.5)
	assert_float(s.global_position.x + half).override_failure_message("the drawing's right edge %.1f is inside the wall (face x 620)" % (s.global_position.x + half)).is_less_equal(620.0)
	assert_float(s.global_position.y).is_equal(FLOOR_Y + R62BRemnant.SINK_PX)


func test_the_rot_serpent_keeps_its_own_husk() -> void:
	await _arena(true, Vector2(300.0, FLOOR_Y - 40.0))
	assert_object(R62BRemnant.place(_boss, &"rot_serpent")).is_null()
	assert_object(R62BRemnant.place(_boss, &"r57_boss")).override_failure_message("the Iron Procession keeps its whole hull: no plate").is_null()


func test_off_nothing_is_left() -> void:
	await _arena(false, Vector2(300.0, FLOOR_Y - 150.0))
	assert_object(R62BRemnant.place(_boss, &"r59_boss")).is_null()
	assert_int(_remnants().size()).is_equal(0)


func test_on_the_death_s_end_leaves_it() -> void:
	await _arena(true, Vector2(260.0, FLOOR_Y - 60.0))
	var d: BossDeath = BossDeath.begin(_boss, &"r59_boss", _hero)
	var n: int = int(d.cfg.get("gone_at_f", 150)) + 2
	for i: int in n:
		d.tick()
	assert_bool(d.gone).is_true()
	assert_int(_remnants().size()).override_failure_message("ON: the death's end left %d remnants" % _remnants().size()).is_equal(1)
	assert_int(R62BRemnant.placed.size()).is_equal(1)

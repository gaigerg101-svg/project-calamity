extends GdUnitTestSuite
## Run 55 lane D, BUGS_D D5 (lane A's walk, 01:2x: "Invalid type in function 'spawn' ... argument 2 (previously freed)" at AcidGlob._splash): a glob whose
## thrower is killed while it is in the air hands its puddle a FREED enemy. Before the fix the splash aborts (a SCRIPT ERROR, no puddle); after it the
## puddle forms with no owner. A defect fix: not behind a row.

const FLOOR_Y: float = MoveKit.FLOOR_Y

var _hero: Hero = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for s: Node in get_tree().get_nodes_in_group(&"enemy_shots"):
		s.free()
	for n: Node in get_tree().get_nodes_in_group(&"acid_puddles"):
		n.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_a_glob_whose_thrower_died_still_makes_its_puddle() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(-400.0, FLOOR_Y), "crisp")
	var e: IchorEnemy = (load("res://game/enemies/gullet_miner/gullet_miner.tscn") as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(0.0, FLOOR_Y)
	_hero.get_parent().add_child(e)
	for _i: int in 3:
		await get_tree().physics_frame
	var before: int = get_tree().get_nodes_in_group(&"acid_puddles").size()
	AcidGlob.spawn(get_tree(), e, Vector2(60.0, FLOOR_Y - 40.0), Vector2(0.5, 0.0), 0.16)
	e.free()  # killed while its glob is in the air
	for _i: int in 60:
		await get_tree().physics_frame
	var after: int = get_tree().get_nodes_in_group(&"acid_puddles").size()
	assert_int(after - before).override_failure_message("the glob landed and its puddle formed with no thrower").is_equal(1)

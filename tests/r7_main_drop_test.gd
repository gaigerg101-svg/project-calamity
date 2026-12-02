extends GdUnitTestSuite
## Run 07 main (GG, 9 Nov: "down on platform should allow you to go down, its little quality of life things we need to continue to get
## right"). F2 AIR > DOWN DROPS THROUGH (default ON): holding Down on a one-way platform drops through it; OFF: only Down + Jump.

const FLOOR_Y: float = MoveKit.FLOOR_Y
const PLAT_TOP: float = FLOOR_Y - 64.0

var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"move_down", &"jump"]:
		Input.action_release(a)
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## A hero standing on a one-way plank 64 px above the floor.
func _on_plank() -> Hero:
	_hero = MoveKit.arena(get_tree(), Vector2(0, PLAT_TOP), "crisp")
	var plank: StaticBody2D = MoveKit.box(_hero.get_parent(), Rect2(-80, PLAT_TOP, 160, 8), Actor.L_ONEWAY)
	plank.add_to_group(&"oneway")
	(plank.get_child(0) as CollisionShape2D).one_way_collision = true
	return _hero


func test_holding_down_drops_through_a_platform() -> void:
	_on_plank()
	await _wait(10)
	assert_bool(_hero.is_on_floor()).is_true()
	assert_float(_hero.global_position.y).is_equal_approx(PLAT_TOP, 1.0)
	Input.action_press(&"move_down")
	await _wait(30)
	Input.action_release(&"move_down")
	assert_float(_hero.global_position.y).is_greater(PLAT_TOP + 32.0)  # he went down past the plank


func test_with_the_row_off_down_alone_keeps_him_on_the_platform() -> void:
	F2Tunables.set_value(&"r7_down_drop", false)
	_on_plank()
	await _wait(10)
	Input.action_press(&"move_down")
	await _wait(30)
	Input.action_release(&"move_down")
	assert_float(_hero.global_position.y).is_equal_approx(PLAT_TOP, 1.0)


func test_down_on_solid_ground_does_nothing() -> void:
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(10)
	Input.action_press(&"move_down")
	await _wait(20)
	Input.action_release(&"move_down")
	assert_bool(_hero.is_on_floor()).is_true()
	assert_float(_hero.global_position.y).is_equal_approx(FLOOR_Y, 1.0)

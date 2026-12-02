extends GdUnitTestSuite
## Run 52 lane E (W's audit #9, Snow ridge s5): a Rime Wisp was already in its TELL the first tick it entered the view (343 px from the hero): an attack from the screen edge.
## With F2 WORLD > R52 SNOW ENEMIES ON its FIRST tell waits until it has been inside the view (<= 300 px) for 40 ticks; with the row OFF it is Run 51's wisp (a tell at once).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const PATH: String = "res://game/enemies/snow/rime_wisp.tscn"

var _hero: Hero = null
var _made: Array[Node] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.register_r52()
	HeroHud.enabled = false
	SnowEnemies.busy_until = 0
	RimeWisp._aurora_checked = false
	RimeWisp._aurora_script = null


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	for n3: Node in get_tree().get_nodes_in_group(&"aurora_light"):
		n3.free()
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	HeroHud.enabled = true
	RimeWisp._aurora_checked = false
	RimeWisp._aurora_script = null
	F2Tunables.end_test()


func _wisp(dx: float) -> RimeWisp:
	if _hero == null:
		_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
		_hero.invulnerable = true
	var e: RimeWisp = (load(PATH) as PackedScene).instantiate() as RimeWisp
	e.position = Vector2(dx, FLOOR_Y - 76.0)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


## The tick (counted from 0 at the first physics frame after placing it) a wisp first enters its tell, or -1 within `max_f` ticks.
func _first_tell(e: RimeWisp, max_f: int) -> int:
	for t: int in max_f:
		await get_tree().physics_frame
		_hero.global_position = Vector2(0.0, FLOOR_Y)
		_hero.velocity = Vector2.ZERO
		if e.state == &"tell":
			return t
	return -1


func test_row_off_the_wisp_tells_the_moment_it_is_in_range() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, false)
	var e: RimeWisp = _wisp(330.0)
	var t: int = await _first_tell(e, 90)
	assert_int(t).override_failure_message("row OFF: a wisp 330 px out tells within 90 ticks (Run 51)").is_between(0, 60)


func test_row_on_the_first_tell_waits_until_it_has_been_in_view() -> void:
	F2Tunables.set_value(F2Tunables.R52_SNOW_ENEMIES, true)
	var e: RimeWisp = _wisp(330.0)
	var t: int = await _first_tell(e, 400)
	assert_int(t).override_failure_message("row ON: it must still attack, and not before 40 ticks inside 300 px").is_greater_equal(40)
	assert_int(e._r52_near_f).is_greater_equal(RimeWisp.R52_SEEN_F)

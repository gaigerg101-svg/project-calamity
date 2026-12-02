extends GdUnitTestSuite
## Day 01 wave close (art lane, review A2 item 2): the arrow leaves exactly from the bow string of the RELEASE drawing.
## Night 02 A4: rewritten for the rig hero. The bow's drawings are now Morcant's own (pose table data/anim/hero_sagitta.json, rig sheet
## "bow_draw" / "bow_loose" at 16 aims), so the contract is checked on them: MoveRunner.advance() shows the drawing before projectile_cb and
## HeroCombat._socket reads the drawing on screen, so the shot origin (HeroCombat.shot_log) must sit on the hero plus the release drawing's
## `bow_string` socket (x mirrored by facing), for the quick arrow and for the charged plasma shot, facing right and left.
## RETIRED on purpose: the six cases of the baked 3D hero ("down_shot", "backstep_shot", "quick_shot" strips of hero_v2). The baked hero is no
## longer the game's hero, and the old down / low shots (sagitta_down, sagitta_backstep) are not picked any more: down + attack with the bow
## shoots at the pointer like any other attack (docs/reports/night02/A4.md).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const TOL_PX: float = 2.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	HeroCombat.showcase_only = false


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	Bridge.stop()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _setup(hero_x: float, facing: int) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = facing
	_hero.combat.set_slot(&"a", &"sagitta")
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0 * float(facing), -30.0)  # aimed ahead and a little up
	await _wait(8)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## Steps up to `frames` physics ticks until a shot leaves; returns [the shot's origin relative to the hero, the release drawing's bow_string
## relative to the hero] (both measured on the tick that fired, from the hero's position then), or [] if nothing was shot.
func _catch_shot(frames: int) -> Array[Vector2]:
	var shots0: int = _hero.combat.shots
	for f: int in frames:
		await _wait(1)
		if _hero.combat.shots > shots0:
			var e: Dictionary = _hero.combat.shot_log[_hero.combat.shot_log.size() - 1]
			var at: Vector2 = _hero.global_position
			return [Vector2(float(e["x"]), float(e["y"])) - at, _hero.visual.socket(&"bow_string") - at]
	return []


func _assert_on_string(id: String, got: Array[Vector2], facing: int) -> void:
	assert_bool(got.is_empty()).override_failure_message("%s: no arrow left" % id).is_false()
	if got.is_empty():
		return
	assert_str(String(_hero.combat.shot_log[_hero.combat.shot_log.size() - 1]["id"])).is_equal(id)
	var err: float = got[0].distance_to(got[1])
	assert_float(err).override_failure_message("%s facing %d: the arrow left %s from the hero, the release drawing's string is at %s (%.1f px off)" % [
		id, facing, str(got[0]), str(got[1]), err]).is_less_equal(TOL_PX)
	assert_float(signf(got[0].x)).override_failure_message("%s facing %d: the arrow left behind him" % [id, facing]).is_equal(float(facing))


func test_the_quick_arrow_leaves_the_release_drawings_string_facing_right() -> void:
	await _quick(1)


func test_the_quick_arrow_leaves_the_release_drawings_string_facing_left() -> void:
	await _quick(-1)


func _quick(facing: int) -> void:
	await _setup(300.0, facing)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var got: Array[Vector2] = await _catch_shot(14)
	_assert_on_string("sagitta_quick", got, facing)


func test_the_plasma_shot_leaves_the_release_drawings_string_facing_right() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)  # Run 10 C1: a full charge is the laser now; OFF = the Run 09 plasma shot
	await _plasma(1)


func test_the_plasma_shot_leaves_the_release_drawings_string_facing_left() -> void:
	F2Tunables.set_value(&"r10_bow_laser", false)  # Run 10 C1: a full charge is the laser now; OFF = the Run 09 plasma shot
	await _plasma(-1)


func _plasma(facing: int) -> void:
	F2Tunables.set_value(&"r11a_auto_charge", false)  # Run 11 A4: this checks hold-and-release; AUTO-FIRE fires during the hold (r11_abilities_test checks it)
	await _setup(300.0, facing)
	Input.action_press(&"attack_b")
	await _wait(32)  # a full charge
	Input.action_release(&"attack_b")
	var got: Array[Vector2] = await _catch_shot(8)
	_assert_on_string("sagitta_plasma", got, facing)


func test_the_arrow_of_a_pointer_aimed_shot_leaves_the_drawing_of_that_aim() -> void:
	# the release drawing is the one of the pointer's aim: aimed 54 degrees up the string sits above the hand, aimed straight ahead it is level
	await _setup(300.0, 1)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(60.0, -90.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var up: Array[Vector2] = await _catch_shot(14)
	_assert_on_string("sagitta_quick", up, 1)
	await _wait(40)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + Vector2(120.0, 6.0)
	await _wait(2)
	Input.action_press(&"attack_a")
	await _wait(1)
	Input.action_release(&"attack_a")
	var level: Array[Vector2] = await _catch_shot(14)
	_assert_on_string("sagitta_quick", level, 1)
	assert_float(up[0].y).override_failure_message("up %s level %s" % [str(up[0]), str(level[0])]).is_less(level[0].y - 8.0)

extends GdUnitTestSuite
## Run 05 main: with the PixelLab body on (GG's default since 8 Nov), every weapon's held attack still hits a dummy in front of him,
## the same as on the rig (lane C saw the base magic bolt land nothing in a paths capture with the body on).

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func before_test() -> void:
	F2Tunables.clear_for_test()
	# Run 36 P0 (after clear_for_test, which wipes every pinned value): this suite pins the Run 34 numbers = the OFF side of FAIR_ROW, HIT_ROW (Run 35 changed them on purpose; the ON side has its own r35 suites)
	F2Tunables.set_value(R35Combat.FAIR_ROW, false)
	F2Tunables.set_value(R35Combat.HIT_ROW, false)
	F2Tunables.set_value(R35Combat.STILL_ROW, false)  # Run 36 P0: and of R35 MELEE STILL: the dagger's reach is its swing's own plus the 6 px ground step (no step with the row ON), and the dummy stands 110 px away; tests/r35_c_melee_still_test.gd checks the row ON
	F2Tunables.set_value(CheatsPage.FINISHERS, true)  # Run 07 B0: the dummy stands 110 px away, out of a plain swing's reach; the third-hit finisher (off by default now) is what reaches it
	HeroHud.enabled = false


func after_test() -> void:
	for a: StringName in [&"attack_a", &"move_right"]:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	_hero = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _hits(type: StringName, body_on: bool) -> int:
	Hero.body_new()
	F2Tunables.set_value(&"hero_body_new", body_on)
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(60.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", type)
	var dummy: StrawDummy = _lab.get("straw_a") as StrawDummy
	dummy.position.x = 60.0 + (66.0 if type == &"ferrum" else 110.0)  # Run 07 A: the PixelLab Ferrum string no longer ends in the 194 px thorns (GG), the blade's own arc reaches about 84 px
	await _wait(10)
	var h0: int = dummy.hit_count
	Input.action_press(&"attack_a")
	await _wait(150)
	Input.action_release(&"attack_a")
	await _wait(20)
	var n: int = dummy.hit_count - h0
	print("R5 PL WEAPONS: %s body %s -> %d hits (wears PL %s)" % [type, "PL" if body_on else "rig", n, str(_hero.wears_pl_body())])
	_lab.queue_free()
	_lab = null
	await _wait(2)
	return n


func test_every_weapon_hits_the_dummy_with_the_pixellab_body_as_on_the_rig() -> void:
	for type: StringName in [&"ferrum", &"umbra", &"arcanum", &"sagitta"]:
		var rig: int = await _hits(type, false)
		var pl: int = await _hits(type, true)
		assert_int(rig).override_failure_message("%s hits on the rig" % type).is_greater(0)
		assert_int(pl).override_failure_message("%s hits with the PixelLab body (rig %d)" % [type, rig]).is_greater(0)


## Run 36 P0: the pinned rows back ON once the suite ends (after_test is also called mid-test by some cases, so it never unpins).
func after() -> void:
	F2Tunables.set_value(R35Combat.FAIR_ROW, true)
	F2Tunables.set_value(R35Combat.HIT_ROW, true)
	F2Tunables.set_value(R35Combat.STILL_ROW, true)

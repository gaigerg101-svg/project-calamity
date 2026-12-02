extends GdUnitTestSuite
## Run 12 C2 (GG: "the shot you send back flies in the direction you're aiming, and much faster"; every class can parry): in the combat lab a
## gold shot comes at him at 2 px/tick; a perfect parry with each weapon sends it toward the mouse (up and BEHIND him, so a plain turn-around
## would fail) at >= 2x the speed it came in at, kind "reflected" with the hero's team. F2 PARRY > AIMED REFLECT OFF = straight back.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0

var _lab: Node
var _hero: Hero


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## One parry trial with `weapon`, the pointer at `aim_off` from his chest. Returns {perfect, vel, before, after}.
func _trial(weapon: StringName, aim_off: Vector2, press_f: int) -> Dictionary:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(900.0, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", weapon)
	await _wait(6)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + aim_off + Vector2(1.0, 0.0)
	await _wait(2)
	_hero.input.mouse_override = _hero.global_position + InputSampler.CHEST + aim_off
	await _wait(2)
	var p: Projectile = Projectile.spawn(get_tree(), &"gold", Vector2(990.0, FLOOR_Y - 26.0), Vector2(-2.0, 0.0), 1, null)
	var arrival: int = -1
	var hp0: int = _hero.hp
	for f: int in 80:
		if f == press_f:
			Input.action_press(&"parry")
		elif f == press_f + 1:
			Input.action_release(&"parry")
		await _wait(1)
		if arrival < 0 and _hero.hp < hp0:
			arrival = f
		if p.kind == &"reflected" and f > press_f + 2:
			break
	Input.action_release(&"parry")
	return {"perfect": _hero.combat.perfect_parries, "vel": p.vel, "kind": p.kind, "team": p.team, "arrival": arrival, "reflect": _hero.combat.last_reflect.duplicate()}


func test_every_class_sends_the_shot_toward_the_aim_at_2x_or_more() -> void:
	F2Tunables.clear_for_test()
	var ref: Dictionary = await _trial(&"ferrum", Vector2(-60.0, -60.0), -1)
	var arrival: int = int(ref["arrival"])
	assert_int(arrival).is_greater(10)
	_lab.queue_free()
	await _wait(2)
	var want: Vector2 = Vector2(-60.0, -60.0).normalized()
	for w: StringName in [&"ferrum", &"sagitta", &"arcanum"]:
		var r: Dictionary = await _trial(w, Vector2(-60.0, -60.0), arrival - 3)
		var v: Vector2 = r["vel"] as Vector2
		assert_str(String(r["kind"])).override_failure_message("%s: the parry did not reflect" % w).is_equal("reflected")
		assert_str(String(r["team"])).is_equal("hero")
		assert_float(v.length()).override_failure_message("%s: %.2f px/tick" % [w, v.length()]).is_greater_equal(4.0)
		assert_float(v.normalized().dot(want)).override_failure_message("%s: flew %s, aim %s" % [w, v.normalized(), want]).is_greater(0.9)
		print("r12c reflect %s: in 2.00 px/tick, out %.2f px/tick (x%.1f) toward %s (aim %s)" % [w, v.length(), v.length() / 2.0, v.normalized().snappedf(0.01), want.snappedf(0.01)])
		_lab.queue_free()
		await _wait(2)

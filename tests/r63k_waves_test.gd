extends GdUnitTestSuite
## Run 63 lane K (W5, FEEL > R63 COMBAT): R63Waves over a sealed room's lock (a stand-in node with SnowLock's `locks` shape: a real SnowLock needs a
## whole SnowRoom). ON: WAVE n / N while the lock runs; the wave's last foe dying near him freezes it and him 12 ticks (per-entity hit-stop: the
## engine's time scale stays 1) and logs "last:<id>:<wave>:<kind>"; a foe dying while others live does nothing. OFF: R63Waves.on() is false (HeroHud
## adds no node).

const FLOOR_Y: float = MoveKit.FLOOR_Y
const TROOPER: String = "res://game/enemies/wasteland/trooper.tscn"

var _hero: Hero = null
var _waves: R63Waves = null
var _made: Array[Node] = []


class StandInLock extends Node:
	var locks: Array[Dictionary] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	R63Waves.log.clear()


func after_test() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()
	if is_instance_valid(_waves):
		_waves.free()
	_waves = null
	if is_instance_valid(_hero):
		MoveKit.drop(_hero)
	_hero = null
	R63Waves.log.clear()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame


func _foe(x: float) -> IchorEnemy:
	var e: IchorEnemy = (load(TROOPER) as PackedScene).instantiate() as IchorEnemy
	e.position = Vector2(x, FLOOR_Y)
	_hero.get_parent().add_child(e)
	_made.append(e)
	return e


func test_off_is_no_node() -> void:
	F2Tunables.set_value(R63Scope.ROW_COMBAT, false)
	assert_bool(R63Waves.on()).is_false()


func test_on_the_counter_and_the_last_foe() -> void:
	F2Tunables.set_value(R63Scope.ROW_COMBAT, true)
	_hero = MoveKit.arena(get_tree(), Vector2(0, FLOOR_Y), "crisp")
	await _wait(2)
	var a: IchorEnemy = _foe(60.0)
	var b: IchorEnemy = _foe(90.0)
	await _wait(2)
	var lock: StandInLock = StandInLock.new()
	lock.locks.append({"id": "t_lock", "wave": 0, "waves": [[], [{"kind": "trooper"}]], "alive": [a, b], "done": false})
	get_tree().root.add_child(lock)
	_made.append(lock)
	_waves = R63Waves.new()
	_waves.hero = _hero
	_waves.locks_override = [lock]
	get_tree().root.add_child(_waves)
	await _wait(2)
	assert_str(_waves._show).is_equal("WAVE 1 / 2")
	a.dead = true
	await _wait(2)
	assert_int(R63Waves.log.filter(func(s: String) -> bool: return s.begins_with("last:")).size()).override_failure_message("one still lives").is_equal(0)
	b.dead = true
	await _wait(1)
	var lasts: Array = R63Waves.log.filter(func(s: String) -> bool: return s.begins_with("last:"))
	assert_int(lasts.size()).is_equal(1)
	assert_bool(String(lasts[0]).begins_with("last:t_lock:0:wl_trooper")).override_failure_message(str(lasts)).is_true()
	assert_int(_hero.hitstop_f).override_failure_message("the 12-tick freeze on him (near)").is_greater(0)
	assert_float(Engine.time_scale).is_equal(1.0)
	await _wait(2)
	assert_int(R63Waves.log.filter(func(s: String) -> bool: return s.begins_with("last:")).size()).override_failure_message("once per wave").is_equal(1)

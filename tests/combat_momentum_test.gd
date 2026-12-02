extends GdUnitTestSuite
## Day 01, GG 10:50: "do not let any attack move you backwards or stop momentum". Every AttackData keeps the hero's own
## motion (move_mode free, or the small air stall "hang" GG likes); a hero running at full speed keeps full speed through
## held attacks of every type and a parry, on the ground he never freezes on his own hits, and nothing pushes him back.

const LAB: String = "res://rooms/combat/combat_lab.tscn"
const FLOOR_Y: float = 320.0
const ATTACKS: String = "res://data/attacks/"

var _lab: Node
var _hero: Hero


func after_test() -> void:
	for a: StringName in InputSampler.ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_lab):
		_lab.queue_free()
	_lab = null
	Projectile.clear_pool()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The lab with the turret off, the hero on the floor at x facing right with `type` in slot A, a straw dummy `dummy_dx` px
## ahead of him (in his path: dummies have no collision, he runs through them).
func _setup(type: StringName, hero_x: float = 60.0, dummy_dx: float = 150.0) -> void:
	_lab = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_lab)
	_hero = _lab.get_node("Hero") as Hero
	(_lab.get("turret") as TurretDummy).enabled = false
	_hero.position = Vector2(hero_x, FLOOR_Y)
	_hero.facing = 1
	_hero.combat.set_slot(&"a", type)
	(_lab.get("straw_a") as StrawDummy).position.x = hero_x + dummy_dx
	await _wait(8)


## Runs right until full speed (the Classic ramp is about 38 f), returns the run speed.
func _run_to_full_speed() -> float:
	var run: float = _hero.tuning.run_speed_px_s
	Input.action_press(&"move_right")
	for f: int in 90:
		await _wait(1)
		if _hero.velocity.x >= run - 0.5:
			break
	assert_float(_hero.velocity.x).override_failure_message("never reached run speed %.0f (vx %.1f)" % [run, _hero.velocity.x]).is_greater_equal(run - 0.5)
	return run


func test_no_attack_data_moves_the_hero_back_or_stops_him() -> void:
	var bad: Array[String] = []
	for f: String in DirAccess.get_files_at(ATTACKS):
		if not f.ends_with(".tres"):
			continue
		var d: AttackData = load(ATTACKS + f) as AttackData
		if d.move_mode != &"free" and d.move_mode != &"hang":
			bad.append("%s move_mode %s" % [d.id, d.move_mode])
		if d.move_speed_px_s != 0.0 or d.hop_px_s != 0.0 or d.recoil_px_s != 0.0:
			bad.append("%s speed %.0f hop %.0f recoil %.0f" % [d.id, d.move_speed_px_s, d.hop_px_s, d.recoil_px_s])
	assert_array(bad).override_failure_message("attacks that move or stop the hero: %s" % str(bad)).is_empty()


## Holding attack while running through a dummy: every tick the hero moves at full run speed (no freeze on his own hits,
## no slow-down, never a step back), and the dummy is hit.
func _held_attack_keeps_speed(type: StringName) -> void:
	await _setup(type)
	var run: float = await _run_to_full_speed()
	var dummy: StrawDummy = _lab.get("straw_a") as StrawDummy
	var hits0: int = dummy.hit_count
	Input.action_press(&"attack_a")
	var x_prev: float = _hero.global_position.x
	var slow: Array[String] = []
	var attacked: int = 0
	for f: int in 70:
		await _wait(1)
		if _hero.state == &"attack":
			attacked += 1
		var dx: float = _hero.global_position.x - x_prev
		x_prev = _hero.global_position.x
		if dx < run / 60.0 - 0.01 or _hero.velocity.x < run - 0.5:
			slow.append("f%d dx %.2f vx %.1f %s hitstop %d" % [f, dx, _hero.velocity.x, _hero.state, _hero.hitstop_f])
	Input.action_release(&"attack_a")
	Input.action_release(&"move_right")
	assert_int(attacked).override_failure_message("%s: the hero never attacked" % type).is_greater(20)
	assert_array(slow).override_failure_message("%s: the attack slowed the hero: %s" % [type, str(slow.slice(0, 6))]).is_empty()
	if type == &"ferrum":
		assert_int(dummy.hit_count).override_failure_message("the held slashes never hit the dummy").is_greater(hits0)


func test_held_sword_keeps_full_run_speed_through_a_dummy() -> void:
	await _held_attack_keeps_speed(&"ferrum")


func test_held_bow_keeps_full_run_speed() -> void:
	await _held_attack_keeps_speed(&"sagitta")  # Run 22 (R22-L14): BOW DRAW SLOWS HIM retired (OFF)


func test_held_magic_keeps_full_run_speed() -> void:
	await _held_attack_keeps_speed(&"arcanum")


func test_held_daggers_keep_full_run_speed() -> void:
	await _held_attack_keeps_speed(&"umbra")


func test_a_parry_while_running_keeps_full_speed() -> void:
	await _setup(&"ferrum", 60.0, 400.0)
	var run: float = await _run_to_full_speed()
	Input.action_press(&"parry")
	await _wait(1)
	Input.action_release(&"parry")
	var parried: bool = false
	var slow: Array[String] = []
	for f: int in 22:
		await _wait(1)
		if _hero.combat.runner.running and _hero.combat.runner.data.is_parry():
			parried = true
		if _hero.velocity.x < run - 0.5:
			slow.append("f%d vx %.1f %s" % [f, _hero.velocity.x, _hero.state])
	Input.action_release(&"move_right")
	assert_bool(parried).override_failure_message("no parry started").is_true()
	assert_array(slow).override_failure_message("the parry slowed the hero: %s" % str(slow.slice(0, 6))).is_empty()

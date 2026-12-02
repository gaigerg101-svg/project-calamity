extends GdUnitTestSuite
## Run 16 lane A, Session 4: the Fall (the finale's `fall` phase) on the brain, with no Run 15 picker left in it: the Plunge, the Broken Wing, the
## Shard Ring, the Hurl with empty hands, the Sky Lance, the Clash at 50% and its 60-tick breath (docs/design/DESIRE_FIGHT.md 3.3, rules
## F15, F17 (data), F18; game/bosses/desire_fall.gd). F16 (a safe lane) and F19 (10-40%) are measured by lane E's fall pilot, not here.

const ROOM: String = "res://rooms/finale/finale.tscn"
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"jump", &"dash", &"attack_a", &"attack_b", &"parry", &"grapple", &"skill"]
const OLD: Array[StringName] = [&"shard_ring", &"debris_throw", &"wing_slash", &"sky_lance", &"dive_bomb", &"gale", &"fan", &"tele", &"reach", &"wing_sweep"]
const NEW: Array[StringName] = [&"plunge", &"plunge_fast", &"scythe_air", &"shards", &"hurl", &"lance", &"lance_twin", &"grab"]

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale
var _moves: Array[StringName] = []


func before_test() -> void:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(&"tall_form_r18", false)  # Run 18 A: this suite pins the pre-Run 18 phases (the R18 forms have their own suites)
	F2Tunables.set_value(&"crawl_r18", false)
	F2Tunables.set_value(&"sky_r18", false)
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	_moves.clear()
	Events.boss_move_started.connect(_on_move)


func after_test() -> void:
	Events.boss_move_started.disconnect(_on_move)
	for a: StringName in ACTIONS:
		Input.action_release(a)
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	_hero = null
	_d = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _on_move(_b: Node, id: StringName) -> void:
	_moves.append(id)


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


## The Fall, started from its checkpoint; the hero made sturdy.
func _load(ai: bool) -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	for i: int in 240:
		await _wait(1)
		if _room.stage == &"fall" and _d.stage == &"fall":
			break
	_hero.max_hp = 999
	_hero.hp = 999
	if not ai:
		F2Tunables.set_value(&"desire_ai", false)
	await _wait(3)


func _run(move: StringName, max_ticks: int = 300) -> void:
	_d.start_attack(move)
	for i: int in max_ticks:
		await _wait(1)
		if _d.move_id == &"" and _d.state != &"attack":
			break


## Nothing from Run 15 is left in the Fall: its table holds contract moves only, and a soak across its health starts none of the old ones.
func test_the_fall_has_no_run_15_attacks_left() -> void:
	await _load(true)
	assert_str(String(_room.stage)).is_equal("fall")
	assert_bool(_d.brain.table().is_empty()).is_false()
	for e: Variant in _d.brain.table():
		var id: StringName = StringName(String((e as Dictionary)["id"]))
		assert_bool(DesireMoves.has_move(id) and DesireMoves.built(id)).override_failure_message("%s is not a built contract move" % id).is_true()
	for share: float in [1.0, 0.7, 0.45, 0.3]:
		_d.health.hp = roundi(float(_d.health.max_hp) * share)
		await _wait(420)
	assert_bool(_moves.size() >= 6).override_failure_message("only %d moves started: %s" % [_moves.size(), str(_moves)]).is_true()
	for m: StringName in _moves:
		assert_bool(OLD.has(m)).override_failure_message("a Run 15 attack started in the Fall: %s" % m).is_false()
		assert_bool(NEW.has(m)).override_failure_message("%s is not one of the Fall's moves" % m).is_true()
	for want: StringName in [&"plunge", &"shards", &"lance"]:  # Run 17 A: the Fall is these three
		assert_bool(_moves.has(want) or _moves.has(StringName(String(want) + "_fast"))).override_failure_message("%s never started in the soak: %s" % [want, str(_moves)]).is_true()


## The Shard Ring: six shards, 9 ticks apart, none before tick 48, each one's aim fixed 8 ticks before it leaves.
func test_the_shard_ring_leaves_one_at_a_time_with_its_aim_locked() -> void:
	await _load(false)
	var locks0: int = _d.shard_locks
	var launches0: int = _d.shard_launches
	_d.start_attack(&"shards")
	var lock_ticks: Array[int] = []
	var launch_ticks: Array[int] = []
	for i: int in 260:
		await _wait(1)
		if _d.move_id != &"shards":
			break
		if _d.shard_locks - locks0 > lock_ticks.size():
			lock_ticks.append(_d.runner.frame)
		if _d.shard_launches - launches0 > launch_ticks.size():
			launch_ticks.append(_d.runner.frame)
	assert_int(launch_ticks.size()).is_equal(3)  # Run 17 A: 3 shards a ring, 14 ticks apart
	assert_int(lock_ticks.size()).is_equal(3)
	assert_int(launch_ticks[0]).is_greater_equal(48)
	for i: int in launch_ticks.size():
		assert_int(launch_ticks[i] - lock_ticks[i]).override_failure_message("shard %d left %d ticks after its lock" % [i, launch_ticks[i] - lock_ticks[i]]).is_greater_equal(8)
		if i > 0:
			assert_int(launch_ticks[i] - launch_ticks[i - 1]).is_greater_equal(14)
	assert_bool(DesireMoves.build_move(DesireMoves.resolve(&"shards")).parryable).is_true()


## The Sky Lance (F15): its marks show 30 ticks before the column stands. The Plunge and the Broken Wing lock 8 or more ticks before their blow.
func test_the_lance_marks_first_and_the_body_blows_lock() -> void:
	await _load(false)
	var n0: int = _d.lances
	_d.start_attack(&"lance")
	var mark_tick: int = -1
	var tell: int = -1
	for i: int in 160:
		await _wait(1)
		if _d.move_id != &"lance":
			break
		if mark_tick < 0 and _d.lances > n0:
			mark_tick = _d.runner.frame
			for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
				if n is DesireFinaleHazards.Lance:
					tell = (n as DesireFinaleHazards.Lance).tell_f
	assert_int(mark_tick).is_equal(30)
	assert_int(tell).is_greater_equal(24)
	for id: StringName in [&"plunge"]:  # Run 17 A: the Broken Wing and the Clash are cut
		var m: Dictionary = DesireMoves.resolve(id)
		assert_int(int(m["hit_on"]) - int(m["aim_lock"])).override_failure_message("%s locks %d ticks before its blow" % [id, int(m["hit_on"]) - int(m["aim_lock"])]).is_greater_equal(8)
		assert_int(int(m["hit_on"])).override_failure_message("%s: a tell of %d ticks" % [id, int(m["hit_on"])]).is_greater_equal(30)


## The Plunge travels on its hit ticks only, along the line fixed at its lock; the Clash leaves 60 ticks with nothing of its live (lane E's breath).
func test_the_plunge_keeps_its_line_and_the_clash_leaves_a_breath() -> void:
	await _load(false)
	_d.start_attack(&"plunge")
	var first_hit: int = -1
	var moved_before: float = 0.0
	var at_lock: Vector2 = Vector2.ZERO
	for i: int in 160:
		await _wait(1)
		if _d.move_id != &"plunge":
			break
		var f: int = _d.runner.frame
		if f == int(_d.mv["aim_lock"]) + 1:
			at_lock = _d.global_position
		if f == int(_d.mv["hit_on"]) - 2:
			moved_before = (_d.global_position - at_lock).length()
		if first_hit < 0 and _d.hitbox.active:
			first_hit = f
	assert_int(first_hit).is_greater_equal(44)
	assert_float(moved_before).override_failure_message("it moved %.0f px between its lock and its blow" % moved_before).is_less(4.0)

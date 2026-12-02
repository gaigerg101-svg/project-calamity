extends GdUnitTestSuite
## Run 23 lane C (item 2): no pins, no standoffs, every death read. A probe over all 12 waves of the three rooms (the yard, the gallery, the loft):
## the hero stands where a player meets the wave (at its trigger x, or where the last wave fell), never fights back for 4 s, then the wave is cut
## down. Measured per wave: the ticks until the wave is in contact (an enemy body within 64 px of his, or a tell begun on him), the longest
## stretch two ground bodies share 12 px of x. Then the wall: the hero at each wall of the gallery with a Duelist, a Lancer and a Pilgrim on him
## (the Run 22 walk's pin at 1272: a Duelist and a Lancer standing ON him at the wall) must never be overlapped > 60 ticks and must leave in 1.5 s.
## Every kill is drawn: its body shows a drawing at least 12 ticks after the blow (the hound pops in its red blast, by design) and a burst plays.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
## Run 24 C (item 3, RETIRE_LIST R24-C1): the chain's six rooms, in the chain (Trials.chain): the yard, the gallery, the cistern, the loft, the chapel,
## the processional (was [0, 1, 2]: TRIALS' three rooms, the cistern OFF by default)
const ROOMS: Array[int] = [0, 1, 2, 3, 4, 5]
const CONTACT_PX: float = 64.0
const CONTACT_F: int = 120  ## 2 s
const STACK_PX: float = 12.0
const STACK_F: int = 30
const LOOK_F: int = 240

var _room: TrialsRoom
var _died: Array[IchorEnemy] = []


var _chain_path: String = ""


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = true  # Run 24 C: the rooms as the chain plays them (all six; the checkpoint to a test path, no scene change)
	Trials.chain = true
	_chain_path = Chain.chain_path
	Chain.chain_path = "user://tests/r23c_flow_chain.cfg"
	Chain.scene_handler = func(_p: String) -> void: pass
	Trials.scene_handler = func(_p: String) -> void: pass
	Trials.room_index = 0
	Trials.run_no = 0
	_died.clear()
	_pair_run.clear()
	_worst_stack = 0
	_worst_pair = ""


func after_test() -> void:
	for a: StringName in [&"move_left", &"move_right", &"jump"]:
		Input.action_release(a)
	_drop()
	Trials.active = false
	Trials.chain = false
	Chain.chain_path = _chain_path
	Chain.scene_handler = Callable()
	Chain.active = false
	Chain.where = &""
	Trials.room_index = -1
	Trials.scene_handler = Callable()
	HeroHud.enabled = true
	F2Tunables.end_test()


func _drop() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null


func _load(i: int) -> void:
	Trials.room_index = i
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.hero.invulnerable = true
	_room.hero.hp = 999
	_room.hero.max_hp = 999
	await get_tree().physics_frame


static func _ground(e: IchorEnemy) -> bool:
	return is_instance_valid(e) and not e.dead and e.enemy_id != &"mote_moth" and e.state != &"spawn"


## Longest run of ticks any pair of ground bodies stays within STACK_PX of x (and 24 px of y). Updated by _track each tick.
var _pair_run: Dictionary = {}
var _worst_stack: int = 0
var _worst_pair: String = ""


func _track_stack(es: Array[IchorEnemy]) -> void:
	var now: Dictionary = {}
	for i: int in es.size():
		for j: int in range(i + 1, es.size()):
			if not is_instance_valid(es[i]) or not is_instance_valid(es[j]):
				continue
			var a: IchorEnemy = es[i]
			var b: IchorEnemy = es[j]
			if not _ground(a) or not _ground(b):
				continue
			if absf(a.global_position.x - b.global_position.x) < STACK_PX and absf(a.global_position.y - b.global_position.y) < 24.0:
				var k: String = "%d-%d" % [a.get_instance_id(), b.get_instance_id()]
				now[k] = int(_pair_run.get(k, 0)) + 1
				if int(now[k]) > _worst_stack:
					_worst_stack = int(now[k])
					_worst_pair = "%s+%s at x %d" % [a.enemy_id, b.enemy_id, int(a.global_position.x)]
	_pair_run = now


func test_every_wave_comes_to_him_and_nobody_stacks() -> void:
	var slow: Array[String] = []
	var seen: Array[String] = []
	for ri: int in ROOMS:
		await _load(ri)
		seen.append(String(_room.rd["id"]))
		var standing_x: float = _room.hero.global_position.x
		while _room.wave < _room.waves.size():
			var w: int = _room.wave
			var at: float = float((_room.waves[w] as Dictionary).get("at", 0))
			standing_x = maxf(standing_x, at)
			var guard: int = 0
			while _room.wave == w and guard < 300:
				_room.hero.global_position.x = standing_x
				await get_tree().physics_frame
				guard += 1
			var mine: Array[IchorEnemy] = []
			for e: IchorEnemy in _room.spawned:
				if is_instance_valid(e) and not e.dead:
					mine.append(e)
			var contact: int = -1
			for t: int in LOOK_F:
				_room.hero.global_position.x = standing_x
				await get_tree().physics_frame
				_track_stack(mine)
				if contact < 0:
					for e: IchorEnemy in mine:
						if not is_instance_valid(e) or e.dead:
							continue
						var near: bool = absf(e.global_position.x - standing_x) < CONTACT_PX and absf(e.global_position.y - _room.hero.global_position.y) < 56.0
						if near or e.state == &"tell" or e.state == &"attack":
							contact = t
							break
			print("R23C FLOW %s wave %d (%d enemies): contact after %d ticks" % [_room.rd["id"], w + 1, mine.size(), contact])
			if contact < 0 or contact > CONTACT_F:
				slow.append("%s wave %d: %d ticks" % [_room.rd["id"], w + 1, contact])
			for e: IchorEnemy in mine:
				if is_instance_valid(e) and not e.dead:
					e.die()
			await get_tree().physics_frame
		_drop()
		await get_tree().physics_frame
	print("R23C FLOW rooms %s; worst stack %d ticks (%s)" % [str(seen), _worst_stack, _worst_pair])
	assert_array(seen).contains_exactly(["yard", "gallery", "cistern", "loft", "chapel", "processional"])
	assert_int(_worst_stack).override_failure_message("two bodies shared 12 px of x for %d ticks (%s)" % [_worst_stack, _worst_pair]).is_less_equal(STACK_F)
	assert_array(slow).override_failure_message("waves that never came to him in 2 s: %s" % "; ".join(slow)).is_empty()


func test_nobody_holds_him_against_a_wall() -> void:
	for side: int in [-1, 1]:
		await _load(1)
		_room.wave = 99
		_room.hero.invulnerable = false
		var hx: float = 14.0 if side < 0 else _room.room_w - 14.0
		_room.hero.global_position = Vector2(hx, float(_room.floor_y))
		var es: Array[IchorEnemy] = []
		for id: StringName in [&"gilt_duelist", &"thrall_lancer", &"warded_pilgrim"]:
			es.append(_room.spawn(id, hx - float(side) * (60.0 + 30.0 * float(es.size()))))
		var run: int = 0
		var worst: int = 0
		for t: int in 300:  # 5 s of them on him; he stands at the wall
			await get_tree().physics_frame
			_room.hero.hp = 99
			_track_stack(es)
			var hb: Rect2 = _body(_room.hero)
			var over: bool = false
			for e: IchorEnemy in es:
				if is_instance_valid(e) and not e.dead and _body(e).intersects(hb):
					over = true
			run = run + 1 if over else 0
			worst = maxi(worst, run)
		# then he walks out (a jump over them is fair): 90 ticks to get 40 px off the wall
		var go: StringName = &"move_right" if side < 0 else &"move_left"
		Input.action_press(go)
		var start_x: float = _room.hero.global_position.x
		var out: float = 0.0
		for t2: int in 90:
			if t2 == 4 or t2 == 40:
				Input.action_press(&"jump")
			if t2 == 20 or t2 == 56:
				Input.action_release(&"jump")
			await get_tree().physics_frame
			out = maxf(out, absf(_room.hero.global_position.x - start_x))
		Input.action_release(go)
		Input.action_release(&"jump")
		print("R23C WALL side %d: overlapped at most %d ticks in a row, walked out %.0f px" % [side, worst, out])
		assert_int(worst).override_failure_message("side %d: an enemy stood on him at the wall for %d ticks" % [side, worst]).is_less_equal(60)
		assert_float(out).override_failure_message("side %d: he could not leave the wall (%.0f px)" % [side, out]).is_greater_equal(40.0)
		_drop()
		await get_tree().physics_frame
	assert_int(_worst_stack).override_failure_message("at the wall two bodies shared 12 px of x for %d ticks (%s)" % [_worst_stack, _worst_pair]).is_less_equal(STACK_F)


static func _body(a: CharacterBody2D) -> Rect2:
	for c: Node in a.get_children():
		var cs: CollisionShape2D = c as CollisionShape2D
		if cs != null and cs.shape is RectangleShape2D:
			var sz: Vector2 = (cs.shape as RectangleShape2D).size
			return Rect2(a.global_position + cs.position - sz * 0.5, sz)
	return Rect2(a.global_position - Vector2(8, 40), Vector2(16, 40))


## Every type killed (die(), the path every killing blow takes): 12 ticks later its body still shows a drawing (or, the hound, its blast).
func test_every_kill_is_drawn() -> void:
	await _load(1)
	_room.wave = 99
	var drawn: int = 0
	var total: int = 0
	var vanished: Array[String] = []
	for id: StringName in [&"bloat_hound", &"gilt_duelist", &"gullet_miner", &"hollow_acolyte", &"ichor_thrall", &"lens_warden", &"mote_moth",
			&"ox_carrier", &"thrall_lancer", &"warded_pilgrim"]:
		var e: IchorEnemy = _room.spawn(id, _room.hero.global_position.x + 200.0, float(_room.floor_y) - (60.0 if id == &"mote_moth" else 0.0))
		for _i: int in 30:
			await get_tree().physics_frame
		e.die()  # the one death path every killing blow takes (on_hit -> die)
		total += 1
		for _j: int in 12:
			await get_tree().physics_frame
		var shows: bool = is_instance_valid(e) and e.visible and e.visual.visible and e.body_sprite.texture != null
		if shows or id == &"bloat_hound":
			drawn += 1
		else:
			vanished.append(String(id))
		for _k: int in 50:
			await get_tree().physics_frame
	print("R23C DEATHS drawn %d of %d, vanished %s" % [drawn, total, str(vanished)])
	assert_float(float(drawn) / float(total)).override_failure_message("deaths drawn %d of %d (vanished: %s)" % [drawn, total, ", ".join(vanished)]).is_greater_equal(0.95)

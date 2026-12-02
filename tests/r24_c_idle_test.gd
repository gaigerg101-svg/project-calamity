extends GdUnitTestSuite
## Run 24 lane C (item 4): the ranged keepers never stand 1-2 s still at their range. The Acolyte and the Miner, in their keep band with a hero who
## does not move, take a small step at least every ~1 s (the longest idle-and-still stretch < 70 ticks); the Lens Warden, crouched behind its
## mantlet out of sight range, peeks over it now and then (its open-side stance, existing drawings) and its cover never moves.

const ROOM: String = "res://rooms/trials/trials_room.tscn"
const HERO_X: float = 300.0

var _room: TrialsRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Trials.active = false
	Trials.room_index = 0
	Trials.run_no = 0


func after_test() -> void:
	_drop_room()
	Trials.room_index = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


## Run 38 P0: a case that watches two keepers calls _load() twice; the first room (named "World", with its hero in the "hero" group) used to stay in the tree for the rest
## of the gdUnit process, so the next suites' enemies found its hero (the Snow Pilgrim cascade in the sharded gate). Every room goes away at once, even after a failed assert.
func _drop_room() -> void:
	if is_instance_valid(_room):
		if _room.get_parent() != null:
			_room.get_parent().remove_child(_room)
		_room.free()
	_room = null


func _load() -> void:
	_drop_room()
	_room = (load(ROOM) as PackedScene).instantiate() as TrialsRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_room.wave = 99
	_room.hero.invulnerable = true
	_room.hero.hp = 99
	_room.hero.max_hp = 99
	await get_tree().physics_frame


## [longest idle-and-still run, small steps, peeks seen] for one keeper `dist` px ahead of a hero who stands still for `ticks`.
func _watch(id: StringName, dist: float, ticks: int) -> Array:
	await _load()
	_room.hero.global_position = Vector2(HERO_X, float(_room.floor_y))
	var e: IchorEnemy = _room.spawn(id, HERO_X + dist)
	var run: int = 0
	var worst: int = 0
	var peeks: int = 0
	for _t: int in ticks:
		_room.hero.global_position.x = HERO_X
		await get_tree().physics_frame
		if e.dead:
			break
		if e.state == &"idle" and absf(e.velocity.x) < 1.0 and not (e.has_method(&"peeking") and bool(e.call(&"peeking"))):
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
		if e.has_method(&"peeking") and bool(e.call(&"peeking")):
			peeks += 1
	return [worst, e.idle_steps, peeks]


func test_the_acolyte_and_the_miner_step_while_they_keep_their_distance() -> void:
	for row: Array in [[&"hollow_acolyte", 170.0], [&"gullet_miner", 180.0]]:
		var r: Array = await _watch(row[0], float(row[1]), 480)
		print("R24C IDLE %-15s longest still %d ticks, steps %d" % [row[0], int(r[0]), int(r[1])])
		assert_int(int(r[1])).override_failure_message("%s never stepped" % row[0]).is_greater(0)
		assert_int(int(r[0])).override_failure_message("%s stood still %d ticks" % [row[0], int(r[0])]).is_less(70)


## Out of its sight range (it never fires), the Warden crouches; it must not crouch frozen for 2 s: it peeks over the mantlet, and its cover stays put.
func test_the_warden_peeks_over_its_mantlet() -> void:
	var r: Array = await _watch(&"lens_warden", 500.0, 300)
	print("R24C IDLE lens_warden longest still %d ticks, peek ticks %d" % [int(r[0]), int(r[2])])
	assert_int(int(r[2])).is_greater(0)
	assert_int(int(r[0])).is_less(70)

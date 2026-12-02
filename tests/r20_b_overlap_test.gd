extends GdUnitTestSuite
## Run 20 lane B (brief item 2: "a contact becomes a hit with knockback OUTSIDE the silhouette, never drawn on top of him"): in god mode he
## walks into it and swings at it the whole time (the walkthrough's worst case), in each form; the drawn pixels they share (DrawnOverlap,
## the walkthrough's own reader) are never 40+ for more than 2 ticks running. The lane check's walk found 44-193 px in the Cloister while
## he swung (the push-out read his walk drawing, not this tick's attack drawing: it now runs after his visual).

const ROOM: String = "res://rooms/finale/finale.tscn"
var _room: FinaleRoom


func after_test() -> void:
	Input.action_release(&"move_right")
	Input.action_release(&"move_left")
	Input.action_release(&"attack_a")
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	F2Tunables.end_test()


func _walk_in(cp: int, ticks: int) -> Array[int]:
	F2Tunables.clear_for_test()
	F2Tunables.set_value(CheatsPage.GOD, true)
	F2Tunables.set_value(CheatsPage.DAMAGE_X, 10.0)
	FinaleRoom.start_checkpoint = cp
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	var h: Hero = _room.hero
	var d: DesireFinale = _room.desire
	if cp == 3:
		d.fall_open_left = 0
	var run: int = 0
	var worst: int = 0
	var peak: int = 0
	for i: int in ticks:
		await get_tree().physics_frame
		h.hp = h.max_hp
		if d.health.hp < d.health.max_hp / 3:
			d.health.hp = d.health.max_hp
		var right: bool = h.global_position.x < d.global_position.x
		Input.action_press(&"move_right" if right else &"move_left")
		Input.action_release(&"move_left" if right else &"move_right")
		if i % 6 == 0:
			Input.action_press(&"attack_a")
		elif i % 6 == 2:
			Input.action_release(&"attack_a")
		var sh: int = DrawnOverlap.shared(d, h) if d.visual.visible else 0
		peak = maxi(peak, sh)
		if sh >= 40:  # the walkthrough box (80 x 90): his attack drawings count
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
	return [worst, peak]


func test_hall_walk_in_and_swing() -> void:
	var r: Array[int] = await _walk_in(1, 900)
	print("[r20b overlap] Hall: longest run of 40+ shared px %d ticks, peak %d" % [r[0], r[1]])
	assert_int(r[0]).is_less_equal(2)


func test_cloister_walk_in_and_swing() -> void:
	var r: Array[int] = await _walk_in(2, 900)
	print("[r20b overlap] Cloister: longest run of 40+ shared px %d ticks, peak %d" % [r[0], r[1]])
	assert_int(r[0]).is_less_equal(2)


func test_fall_walk_in_and_swing() -> void:
	var r: Array[int] = await _walk_in(3, 900)
	print("[r20b overlap] Fall: longest run of 40+ shared px %d ticks, peak %d" % [r[0], r[1]])
	assert_int(r[0]).is_less_equal(2)

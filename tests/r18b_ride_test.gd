extends GdUnitTestSuite
## Run 18 lane B (the Build 1 critic: "the ride shot jammed to the right edge"; the walkthrough m8 still showed it there): a dive that connects
## near the Fall's side wall puts the pair where the camera stops at its limits, so frame2 could not centre them. The freeze snaps its x into
## the band the camera can centre (as it already snaps its y), and he stands on its back, over it, with the HUD off.

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_ride_shot_is_centred_even_when_the_dive_lands_by_the_wall() -> void:
	var old: Node = get_tree().root.get_node_or_null("World")
	if old != null:
		get_tree().root.remove_child(old)
		old.queue_free()
	# Run 20 C (gate triage, RETIRE_LIST R15): Run 19's drawn ride hides the world and skips the in-world placement; this pins the
	# placement that still runs when the drawn ride is off (F2 row r19b_ride_drawn).
	F2Tunables.set_value(RideShot.ROW, false)
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	for i: int in 240:
		await _wait(1)
		if _room.stage == &"fall":
			break
	F2Tunables.set_value(&"desire_ai", false)
	await _wait(3)
	var d: DesireFinale = _room.desire
	d.visual.set_form(&"true")
	var r: Rect2 = _room.cam.room_rect
	d._fx = r.end.x - 30.0  # by the right wall
	d._snap()
	_room.call(&"_begin_freeze")
	await _wait(2)
	var x: float = d.global_position.x
	assert_float(x).override_failure_message("it is at %s, the camera can centre %s..%s" % [x, r.position.x + 320.0, r.end.x - 320.0]).is_less_equal(r.end.x - 320.0)
	assert_float(x).is_greater_equal(r.position.x + 320.0)
	var h: Hero = _room.hero
	assert_float(absf(h.global_position.x - x)).override_failure_message("he is not on its back").is_less(48.0)
	assert_float(h.global_position.y).is_less(d.global_position.y)
	await _wait(6)  # the bar's own rule ran again: it stays off for the ride and the choice
	assert_bool(_room.bar.visible or _room.bar.is_shown()).override_failure_message("the boss bar came back over the ride shot").is_false()

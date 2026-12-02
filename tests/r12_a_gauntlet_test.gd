extends GdUnitTestSuite
## Run 12 A7: the Gauntlet room: built from the Hall's art, enemies already placed, a door each way, a shaft you can wall-jump up.

const SCENE: String = "res://rooms/test/gauntlet.tscn"
const LAB: String = "res://rooms/test/movement_lab.tscn"

var _room: Node


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false


func after_test() -> void:
	if is_instance_valid(_room):
		get_tree().root.remove_child(_room)
		_room.queue_free()
	_room = null
	Bridge.stop()
	HeroHud.enabled = true
	F2Tunables.end_test()


func test_enemies_are_already_placed_and_t_puts_them_back() -> void:
	_room = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for i: int in 3:
		await get_tree().physics_frame
	var n: int = (_room.get("PLACED") as Array).size()
	assert_int(n).is_greater_equal(8)
	assert_int((_room.get("spawned") as Array).size()).is_equal(n)
	_room.call(&"clear_enemies")
	assert_int((_room.get("spawned") as Array).size()).is_equal(0)
	_room.call(&"place_all")
	assert_int((_room.get("spawned") as Array).size()).is_equal(n)
	assert_object(_room.get("door")).is_not_null()


func test_the_shaft_can_be_climbed_with_wall_jumps() -> void:
	var holds: Dictionary = {"move_right": [], "move_left": [], "jump": []}
	# start on the floor in the shaft against the pillar; kick left and right, up the shaft
	var t: int = 10
	var dir: String = "move_right"
	holds["jump"].append([t, t + 3])
	for k: int in 10:
		holds[dir].append([t, t + 13])  # still held into the wall on the tick of the kick
		holds["jump"].append([t + 12, t + 13])
		dir = "move_left" if dir == "move_right" else "move_right"
		t += 13
	var tape: Dictionary = MoveKit.tape(t + 10, holds, {"preset": "crisp", "spawn": [620, 320], "enemies": [], "no_ui": true})
	Bridge.play(tape)
	_room = (load(SCENE) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	while Bridge.playing:
		await get_tree().physics_frame
	var top: float = INF
	var kicks: int = 0
	for r: Dictionary in Bridge.log_rows:
		top = minf(top, float((r["Hero"] as Dictionary)["y"]))
	kicks = (_room.get("hero") as Hero).wall_jumps_total
	print("R12A gauntlet shaft: %d kicks, feet up to y %.0f (pillar top 176)" % [kicks, top])
	assert_int(kicks).is_greater_equal(3)
	assert_float(top).is_less(176.0)


func test_the_lab_has_the_gauntlet_door() -> void:
	_room = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var doors: Dictionary = _room.get("doors") as Dictionary
	assert_bool(doors.has(&"gauntlet")).is_true()


func test_props_draw_behind_the_hero() -> void:
	_room = (load(LAB) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	for i: int in 3:
		await get_tree().physics_frame
	var hero: Hero = _room.get("hero") as Hero
	var seen: int = 0
	for n: Node in _room.get_children():
		if n is RoomDoor or n is PogoLantern or n is Shrine or n is GrappleRing:
			seen += 1
			assert_int(n.get_index()).override_failure_message("%s draws over him" % n.name).is_less(hero.get_index())
	assert_int(seen).is_greater(8)


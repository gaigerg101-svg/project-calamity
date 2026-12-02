extends GdUnitTestSuite
## Run 45 W (the lead's compositing row: "a front layer where a place reads flat"): FrontDrift is the layer nearer than the hero: dark snow drifts with a lit rim and a few frozen reeds along the bottom of the screen on the
## trail and the ridge, 1.3 x parallax, whole pixels, never taller than 30 px, a CanvasLayer under the HUD. data/config.json r45w front_drift ships false: the lead turns it on after his look.

const SCENE: String = "res://rooms/snow/trail.tscn"
var _room: SnowRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	SnowRoom.reset_for_test()
	FrontDrift.force = -1
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	for n: Node in get_tree().root.get_children():
		if n is SnowRoom:
			n.free()
	FrontDrift.force = -1
	SnowRoom.reset_for_test()
	JumpTo.reset_for_test()
	Chain.leave()
	Story.reset_for_test()
	Kit.force_active = -1
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load() -> void:
	SnowRoom.spawn_on = false
	_room = (load(SCENE) as PackedScene).instantiate() as SnowRoom
	_room.name = "FrontTest"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_a_the_drift_is_deterministic_whole_pixel_and_never_taller_than_30_px() -> void:
	var seen: Dictionary = {}
	for i: int in 600:
		var h: int = FrontDrift.height_at(float(i) * 7.0)
		assert_int(h).is_between(5, FrontDrift.MAX_H)
		assert_int(FrontDrift.height_at(float(i) * 7.0)).override_failure_message("the same drift every run").is_equal(h)
		seen[h] = true
	assert_int(seen.size()).override_failure_message("the drift varies (%d heights)" % seen.size()).is_greater_equal(8)
	var reeds: int = 0
	for x: int in 2000:
		var r: int = FrontDrift.reed_at(float(x))
		assert_bool(r == 0 or (r >= 7 and r <= 15)).is_true()
		if r > 0:
			reeds += 1
	assert_int(reeds).override_failure_message("a reed every ~70 px, not a field").is_between(15, 40)


func test_b_the_trail_has_a_canvas_layer_under_the_hud_the_ridge_has_none_and_the_force_switch_wins() -> void:
	assert_bool(FrontDrift.on()).override_failure_message("data/config.json r45w front_drift is true").is_true()
	assert_array(FrontDrift.rooms()).override_failure_message("the trail only").is_equal(["trail"])
	await _load()
	var layer: CanvasLayer = _room.get_node_or_null(^"FrontLayer") as CanvasLayer
	assert_object(layer).is_not_null()
	assert_int(layer.layer).override_failure_message("over the world, under the HUD (50)").is_between(10, 49)
	assert_object(layer.get_node_or_null(^"FrontDrift")).is_not_null()
	_room.free()
	_room = null
	FrontDrift.force = 0
	await _load()
	assert_object(_room.get_node_or_null(^"FrontLayer")).override_failure_message("force 0 = off").is_null()
	_room.free()
	_room = null
	FrontDrift.force = -1
	SnowRoom.reset_for_test()
	SnowRoom.spawn_on = false
	_room = (load("res://rooms/snow/ridge.tscn") as PackedScene).instantiate() as SnowRoom
	_room.name = "FrontRidge"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_object(_room.get_node_or_null(^"FrontLayer")).override_failure_message("the ridge is not in front_drift_rooms").is_null()
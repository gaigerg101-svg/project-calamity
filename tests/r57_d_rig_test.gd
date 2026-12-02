extends GdUnitTestSuite
## Run 57 lane D: the Iron Procession's rig player (game/bosses/wasteland/r57/art/r57_rig_player.gd) against its data
## (data/bosses/r57_boss_rig.json, written by tools/r57d/rig57.py + overlays57.py). It reads no F2 row (nothing to pin): the art node acts only
## where lane W's boss adds it (behind R57 WASTELAND BOSS, R57Scope.boss_on()).
## - every pose: drawings = holds = anchors, and NO drawing held over 12 ticks (the method's frame budget);
## - what is ON SCREEN is what drawn_pose() says: an unknown pose shows `stand` and says so;
## - the clocks: a loop_from pose plays its head once then loops its tail; a by_px pose steps by px walked (backwards for t < 0);
## - the two depth groups (Back behind the hero, Front in front) and the mirror (flip_h only, whole pixels, symmetric about the origin);
## - the turret's baked angle follows the world angle in both facings; the blade slides in 8 ticks; a break swaps the drawing.

const DATA: String = "res://data/bosses/r57_boss_rig.json"
var _art: R57RigPlayer = null


func before_test() -> void:
	R57RigPlayer.data_path = DATA
	_art = R57RigPlayer.new()
	add_child(_art)


func after_test() -> void:
	R57RigPlayer.data_path = R57RigPlayer.DATA_PATH
	if _art != null and is_instance_valid(_art):
		_art.free()
	_art = null


func test_every_pose_within_budget() -> void:
	var poses: Dictionary = _art.data.get("poses", {}) as Dictionary
	assert_int(poses.size()).is_greater_equal(14)
	for k: String in ["stand", "walk", "brace", "stomp", "ram", "ram_skid", "ram_recover", "aim", "kneel", "kneel_rise", "air", "coil", "squat", "squat_rise", "shed", "plea", "wreck", "hop"]:
		assert_bool(poses.has(k)).override_failure_message("missing pose " + k).is_true()
	for k: String in poses:
		var pd: Dictionary = poses[k] as Dictionary
		var holds: Array = pd["holds"] as Array
		assert_int(holds.size()).override_failure_message(k + ": drawings vs holds").is_equal(int(pd["frames"]))
		assert_int((pd["anchors"] as Array).size()).override_failure_message(k + ": anchors").is_equal(holds.size())
		for h: Variant in holds:
			assert_int(int(h)).override_failure_message("%s holds a drawing %d ticks (> 12)" % [k, int(h)]).is_less_equal(12)


func test_drawn_pose_is_what_shows() -> void:
	_art.set_pose(&"brace", 3)
	assert_str(String(_art.drawn_pose())).is_equal("brace")
	_art.set_pose(&"no_such_pose", 3)
	assert_str(String(_art.drawn_pose())).is_equal("stand")


func test_clocks() -> void:
	# brace: wind-up 4 x 4 ticks, then the 2-drawing tremble (6 + 6) loops
	assert_int(_art.frame_at("brace", 0)).is_equal(0)
	assert_int(_art.frame_at("brace", 15)).is_equal(3)
	assert_int(_art.frame_at("brace", 16)).is_equal(4)
	assert_int(_art.frame_at("brace", 22)).is_equal(5)
	assert_int(_art.frame_at("brace", 28)).is_equal(4)
	assert_int(_art.frame_at("brace", 400)).is_between(4, 5)
	# stomp is a one-off: it stops on its last drawing
	assert_int(_art.frame_at("stomp", 999)).is_equal(10)
	# walk by px: 12 drawings per 40 px
	assert_int(_art.frame_at("walk", 0)).is_equal(0)
	assert_int(_art.frame_at("walk", 4)).is_equal(1)
	assert_int(_art.frame_at("walk", 39)).is_equal(11)
	assert_int(_art.frame_at("walk", 40)).is_equal(0)
	assert_int(_art.frame_at("walk", -4)).is_equal(11)
	# the back-hop: one hop per 72 px, never reversed (W passes t < 0 going backward)
	assert_int(_art.frame_at("hop", -12)).is_equal(1)
	assert_int(_art.frame_at("hop", 12)).is_equal(1)


func test_depth_groups_and_mirror() -> void:
	assert_int((_art.get_node("Back") as Node2D).z_index).is_less(0)
	assert_int((_art.get_node("Front") as Node2D).z_index).is_greater(0)
	assert_object(_art.body_back.get_parent()).is_same(_art.get_node("Back"))
	assert_object(_art.body_front.get_parent()).is_same(_art.get_node("Front"))
	_art.set_pose(&"stand", 0)
	_art.set_facing(1)
	var right: Vector2 = _art.body_front.position
	var w: float = _art.body_front.region_rect.size.x
	_art.set_facing(-1)
	assert_bool(_art.body_front.flip_h).is_true()
	assert_float(_art.body_front.position.x).is_equal(-right.x - w)  # mirrored about the origin's column (the drawing's span flips)
	assert_float(_art.body_front.position.y).is_equal(right.y)
	assert_float(fmod(absf(_art.turret_head.position.x), 1.0)).is_equal(0.0)


func test_turret_angle_both_facings() -> void:
	_art.set_pose(&"aim", 0)
	_art.set_facing(1)
	_art.aim_turret(0.0)
	assert_int(_art.aim_index).is_equal(0)
	_art.set_facing(-1)
	_art.aim_turret(PI)  # straight at him on the left = the drawing's own angle 0, mirrored
	assert_int(_art.aim_index).is_equal(0)
	_art.aim_turret(PI + deg_to_rad(45.0))  # up-left
	assert_vector(_art.muzzle(&"turret")).is_not_equal(Vector2.ZERO)
	assert_float(_art.muzzle(&"turret").y).is_less(-120.0)


func test_blade_and_breaks() -> void:
	_art.set_pose(&"stand", 0)
	assert_bool(_art.blade.visible).is_false()
	_art.set_blade(true)
	for i: int in 8:
		_art._physics_process(1.0 / 60.0)
	assert_float(_art.blade_k).is_equal(1.0)
	assert_bool(_art.blade.visible).is_true()
	_art.break_part(&"turret")
	assert_bool(_art.turret_head.visible).is_false()
	assert_bool(_art.turret_base.visible).is_true()  # the stump
	_art.break_part(&"armour")
	assert_bool(_art.pod.visible).is_false()
	_art.break_part(&"")
	assert_bool(_art.turret_head.visible).is_true()


func test_worn_armour_in_phase_2() -> void:  # the lead 03:13: phase 2 shows the worn hull (X7); the shed's bare hull still wins
	_art.set_pose(&"stand", 0)
	assert_object(_art.body_front.texture).is_equal(_art._texture("body_front"))
	_art._on_phase_changed(2)
	assert_int(_art.wear).is_equal(1)
	assert_object(_art.body_front.texture).is_equal(_art._texture("body_front_worn"))
	_art.set_pose(&"ram", 2)
	assert_object(_art.body_front.texture).is_equal(_art._texture("body_front_worn"))
	_art.break_part(&"armour")
	assert_object(_art.body_front.texture).is_equal(_art._texture("body_front_bare"))
	_art.break_part(&"")
	_art.set_wear(0)
	assert_object(_art.body_front.texture).is_equal(_art._texture("body_front"))

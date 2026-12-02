extends GdUnitTestSuite
## Run 20 lane C (GG's screenshot docs/art_ref/gg_playtest_r19/01_entrance_cutscene.png, 13 Nov): in the entrance, Desire was cut off
## by the frame's right edge during its reveal, and a small white streak (the falling feather) hung in mid-air.
##   * whenever any of its body is in the frame during the entrance, ALL of it (left to right) is in the frame;
##   * no feather falls.

const FINALE: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	HeroHud.enabled = false
	CinemaShot.seen.clear()


func after_test() -> void:
	Beats.headless_on = false
	Beats.clear()
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	CinemaShot.seen.clear()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_its_reveal_is_never_cut_by_the_frame_and_no_feather_falls() -> void:
	Beats.headless_on = true
	Beats.clear()
	Beats.set(&"_seen", {} as Dictionary[StringName, bool])
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	_room = (load(FINALE) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	var seen_intro: bool = false
	var cut: int = 0
	var in_view: int = 0
	var feathers: int = 0
	var worst: String = ""
	var reveal_done: bool = false
	for i: int in 1500:
		await _wait(1)
		var cur: StringName = Beats.canon(Beats.current())
		if cur == &"finale_intro":
			seen_intro = true
		elif seen_intro:
			break
		else:
			continue
		if not _room.find_children("*", "FeatherFall", true, false).is_empty():
			feathers += 1
		var marks: FinaleMarks = FinaleMarks.of(_room)
		if int(marks.get(&"_intro_desc_t")) >= FinaleMarks.INTRO_DESC_F:
			reveal_done = true  # the reveal is over: after the card the view travels back to him and leaves it (that exit is a camera move)
		if reveal_done:
			continue
		var d: DesireFinale = _room.desire
		if not d.visible:
			continue
		var c: Vector2 = _room.cam.get_screen_center_position()
		var view: Rect2 = Rect2(c - Vector2(320.0, 180.0 - 28.0), Vector2(640.0, 360.0 - 56.0))  # inside the entrance's 28 px letterbox
		var body: Rect2 = d.body_rect()
		if not view.intersects(body):
			continue
		in_view += 1
		if body.position.x < view.position.x - 1.0 or body.end.x > view.end.x + 1.0:
			cut += 1
			if worst == "":
				worst = "tick %d body %s view %s" % [i, str(body), str(view)]
	assert_bool(seen_intro).override_failure_message("the entrance never played").is_true()
	assert_int(in_view).override_failure_message("it was never in view").is_greater(120)
	assert_int(cut).override_failure_message("its body was cut by the frame's edge on %d ticks (%s)" % [cut, worst]).is_equal(0)
	assert_int(feathers).is_equal(0)

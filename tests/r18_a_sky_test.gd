extends GdUnitTestSuite
## Run 18 lane A: phase 3, the winged monster in the Fall (docs/design/DESIRE_FIGHT.md section 0.4).
##   - the Fall runs the sky (state sky): the opening is steering with no attack; it circles him and its body stays in the view;
##   - every attack shows its danger >= 30 ticks before it hurts, in its shape; at most 12 shots on screen;
##   - an eye cut gives him mana; no floor drawing ever shows in the sky (r18_a_tall_test covers the guard).

const ROOM: String = "res://rooms/finale/finale.tscn"

var _room: FinaleRoom
var _hero: Hero
var _d: DesireFinale


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()
	Projectile.clear_pool()
	FinaleRoom.start_checkpoint = 3
	FinaleRoom.skip_beats = true


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	FinaleRoom.start_checkpoint = 1
	FinaleRoom.skip_beats = false
	HeroHud.enabled = true
	GameState.reset()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as FinaleRoom
	_room.name = "World"
	get_tree().root.add_child(_room)
	_hero = _room.hero
	_d = _room.desire
	await _wait(3)
	_hero.invulnerable = true
	for i: int in 240:
		await _wait(1)
		if _d.state == &"sky":
			break


func _view() -> Rect2:
	var cam: Camera2D = get_viewport().get_camera_2d()
	return Rect2(cam.get_screen_center_position() - Vector2(320.0, 180.0), Vector2(640.0, 360.0))


func test_opening_then_it_circles_in_view() -> void:
	await _load()
	assert_str(String(_d.state)).is_equal("sky")
	var attacked_in_opening: bool = false
	var out_of_view: int = 0
	for i: int in 600:
		await _wait(1)
		if _d.fall_open_left > 0 and _d.sky.move != &"":
			attacked_in_opening = true
		var body: Rect2 = _d.body_rect()
		if not _view().grow(8.0).encloses(body):
			out_of_view += 1
	print("[r18a sky] out of view %d of 600 ticks" % out_of_view)
	assert_bool(attacked_in_opening).override_failure_message("no attack in the opening").is_false()
	assert_int(out_of_view).is_less_equal(20)


func test_every_attack_marks_its_danger_early() -> void:
	await _load()
	_d.fall_open_left = 0
	for id: StringName in [&"shards", &"plunge", &"lance", &"curtain", &"eyes", &"spiral"]:
		_d.sky.gap = 9999
		_d.marks_shown.clear()
		_d.sky._start(id)
		var first: int = -1
		var tt: int = 0
		var most: int = 0
		for i: int in 260:
			await _wait(1)
			tt += 1
			most = maxi(most, DesireShot.alive(get_tree()))
			var curtain: bool = false
			for n: Node in get_tree().get_nodes_in_group(DesireHazards.GROUP):
				if n is DesireSky.CurtainHazard:
					curtain = true
			if first < 0 and (_d.sky.strike_rect.has_area() or DesireShot.alive(get_tree()) > 0 or curtain):
				first = tt
			if _d.sky.move == &"":
				break
		assert_bool(_d.marks_shown.is_empty()).override_failure_message("%s showed a mark" % id).is_false()
		var m: Dictionary = _d.marks_shown[0]
		print("[r18a sky] %s: mark %s from %d, first danger %d, shots at most %d" % [id, String(m.get("shape", "")), int(m["from"]), first, most])
		assert_int(first - int(m["from"])).override_failure_message("%s: %d ticks ahead" % [id, first - int(m["from"])]).is_greater_equal(30)
		assert_int(most).is_less_equal(DesireShot.cap(3))  # Run 19 brief: the Fall's budget (16; R21-D2: 24 with R21 INFERNAL ON)
		DesireShot.clear_all(get_tree())
		DesireHazards.clear(get_tree())
		await _wait(10)


func test_a_cut_eye_gives_mana() -> void:
	await _load()
	_hero.combat.mana = 10.0
	_d.sky.on_eye_cut()
	assert_float(_hero.combat.mana).is_greater(10.0)


## The critics (Build 1): its dives ended inside him. In the Fall, 20 s with him steering at it: never inside its drawn body over 2 ticks.
func test_never_inside_it_in_the_sky() -> void:
	await _load()
	_d.fall_open_left = 0
	var run: int = 0
	var worst: int = 0
	for i: int in 1200:
		await _wait(1)
		var dx: float = _d.global_position.x - _hero.global_position.x
		Input.action_release(&"move_left")
		Input.action_release(&"move_right")
		if absf(dx) > 10.0:
			Input.action_press(&"move_right" if dx > 0.0 else &"move_left")
		run = run + 1 if _d.overlaps_hero() else 0
		worst = maxi(worst, run)
	Input.action_release(&"move_left")
	Input.action_release(&"move_right")
	print("[r18a sky] steering at it for 20 s: at most %d ticks inside its body" % worst)
	assert_int(worst).is_less_equal(2)

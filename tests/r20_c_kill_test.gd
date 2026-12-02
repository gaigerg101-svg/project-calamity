extends GdUnitTestSuite
## Run 20 lane C, R3 (GG live 10:08: "the kill animation needs to be on the head, it's striking the ground next to it, and it can do a
## black and white impact, so not full gore, and then the hair changes"):
##   * the blade's line (the plunge drawing's blade, 23 px ahead of his feet) goes down through its HEAD (the mirrored lying drawing's
##     skull), measured on the drawings themselves;
##   * on the blow a black-and-white impact frame shows for 2-4 ticks, then the colours come back;
##   * a small burst of ichor (<= 20 drops) that is gone when it lands: no pool, no splats; the halo's shards fall;
##   * then his hair whitens (as before); the blade still waits for the theme's hit.

var _shot: EndingShot = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	GameState.reset()
	CinemaShot.seen.clear()
	EndingShot.test_hit_ticks = 90


func after_test() -> void:
	EndingShot.auto_choice = &""
	EndingShot.test_hit_ticks = -1
	if is_instance_valid(_shot):
		_shot.queue_free()
	_shot = null
	GameState.reset()
	CinemaShot.seen.clear()
	F2Tunables.end_test()


func _wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_blade_line_goes_through_its_head() -> void:
	# its head in the lying drawing: the column band of its hair + face (unflipped x 119..140), shown flipped by CinemaShot.show_cell:
	# stage x = IT_X + (cell - 1 - ux) - (cell - anchor)  (Run 34 lead: the old mirror, IT_X + 159 - ux - 87, was 14 px too far left)
	var lying: Image = (load("res://assets/cutscenes/end/desire_lying.png") as Texture2D).get_image()
	var cw: int = 160
	var head_l: float = EndingShot.IT_X + float(cw - 1 - 140) - float(cw - EndingShot.LYING_ANCHOR.x)
	var head_r: float = EndingShot.IT_X + float(cw - 1 - 119) - float(cw - EndingShot.LYING_ANCHOR.x)
	# the blade in the plunge drawing (cell 5): its longest light vertical run right of the body
	var stab: Image = (load("res://assets/cutscenes/end/hero_stab.png") as Texture2D).get_image()
	var best_x: int = -1
	var best_run: int = 0
	for x: int in range(70, 128):
		var run: int = 0
		var mx: int = 0
		for y: int in 96:
			run = run + 1 if stab.get_pixel(5 * 128 + x, y).a > 0.5 else 0
			mx = maxi(mx, run)
		if mx > best_run:
			best_run = mx
			best_x = x
	var blade_x: float = EndingShot.KILL_X + float(best_x - 62)
	assert_float(blade_x).override_failure_message("the blade at x %.0f, its head %.0f..%.0f" % [blade_x, head_l, head_r]).is_between(head_l + 3.0, head_r - 3.0)
	assert_bool(lying.get_width() >= 160).is_true()
	# Run 34 lead: the blade's column falls on an opaque skull/face pixel of the flipped frame 0, at or above HEAD_AT's height
	var ux: int = cw - 1 - int(round(blade_x - EndingShot.IT_X + float(cw - EndingShot.LYING_ANCHOR.x)))
	var top_y: int = EndingShot.LYING_ANCHOR.y - int(EndingShot.GROUND - EndingShot.HEAD_AT.y) - 12
	var hit: bool = false
	for y: int in range(maxi(0, top_y), EndingShot.LYING_ANCHOR.y + 1):
		if lying.get_pixel(ux, y).a > 0.5:
			hit = true
	assert_bool(hit).override_failure_message("the blade column (unflipped x %d) meets no drawn pixel of its head" % ux).is_true()
	assert_float(EndingShot.HEAD_AT.x).is_between(head_l, head_r)


func test_the_blow_has_a_black_and_white_frame_a_small_burst_then_the_hair_changes() -> void:
	EndingShot.auto_choice = &"killed"
	_shot = EndingShot.play(get_tree())
	var max_drops: int = 0
	var bw_ticks: int = 0
	var after_bw_colour: bool = false
	var blade_at: int = -1
	var n: int = 0
	var hair_after: float = 0.0
	while n < 2400 and is_instance_valid(_shot) and not _shot.done:
		await _wait(1)
		n += 1
		if _shot.blade_in and blade_at < 0:
			blade_at = n
		max_drops = maxi(max_drops, _shot._drops.size())
		if _shot.bw_f >= 0:
			bw_ticks += 1
		elif bw_ticks > 0 and not after_bw_colour:
			after_bw_colour = float(_shot._mat_d.get_shader_parameter(&"tint_k")) < 0.5
		if blade_at > 0 and n > blade_at + 200:
			hair_after = maxf(hair_after, _shot.hair_limit)
			break
	assert_int(blade_at).override_failure_message("the blade never went in").is_greater(0)
	assert_int(bw_ticks).override_failure_message("black-and-white frame: %d ticks" % bw_ticks).is_between(2, 4)
	assert_bool(after_bw_colour).override_failure_message("the colours did not come back").is_true()
	assert_int(max_drops).is_between(6, 20)
	assert_int(_shot._shards.size()).override_failure_message("the halo did not shatter").is_greater(4)
	assert_float(hair_after).override_failure_message("his hair did not change after the kill").is_greater(10.0)


func _holds(choice: StringName) -> Dictionary:
	EndingShot.auto_choice = choice
	_shot = EndingShot.play(get_tree())
	var last: Dictionary = {}
	var run: Dictionary = {}
	var worst: Dictionary = {}
	var n: int = 0
	while n < 4000 and is_instance_valid(_shot) and not _shot.done:
		await _wait(1)
		n += 1
		if not is_instance_valid(_shot) or _shot.done:
			break
		for who: String in ["hero", "desire"]:
			var sp: Sprite2D = _shot.hero if who == "hero" else _shot.desire
			if not sp.visible or _shot.shot < 3 or (who == "desire" and (_shot.blade_in or _shot.amber_k >= 1.0)):  # dead (its breath stops; the drip moves) / set to amber: authored stillness
				run[who] = 0
				last[who] = ""
				continue
			var key: String = "%s|%s|%s" % [sp.texture.resource_path if sp.texture != null else "", str(sp.region_rect), str(sp.position)]
			run[who] = int(run.get(who, 0)) + 1 if key == String(last.get(who, "")) else 1
			last[who] = key
			if int(run[who]) > int((worst.get(who, [0, ""]) as Array)[0]):
				worst[who] = [int(run[who]), "shot %d st %d %s" % [_shot.shot, _shot.st, key]]
	return worst


func test_the_endings_hold_no_drawing_over_12_ticks() -> void:
	# Run 20 C (R1: "the endings: no long still holds"): his drawing and its drawing (place included) never sit still over 12 ticks in
	# either ending's shots (the choice, before them, is a breathing loop; the card's last shot shows neither)
	var k: Dictionary = await _holds(&"killed")
	if is_instance_valid(_shot):
		_shot.queue_free()
	await _wait(2)
	var sp: Dictionary = await _holds(&"spared")
	var report: String = "kill %s / spare %s" % [str(k), str(sp)]
	for d: Dictionary in [k, sp]:
		for who: String in d.keys():
			assert_int(int((d[who] as Array)[0])).override_failure_message(report).is_less_equal(12)

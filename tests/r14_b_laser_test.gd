extends GdUnitTestSuite
## Run 14 lane B (GG: "on the first frame of a laser shot, the area around it goes black or looks wrong"). The cause was Juice's release frame for
## beams: a two-tone disc 84 px round him (ink under the threshold: a black hole in a dark room; cream over it: a white disc at sunset).
## This suite pins the fix at the source (a beam release draws nothing over the world; the impact shader never darkens) and, in a windowed run,
## measures the picture itself. The measured check for every room is `python -I tools/r14/b_laser_check.py <frames>` (tools/r14/capture_b.py runs it
## and fails when the scene away from the beam is darker on the first frame than on the frame before).


func before_test() -> void:
	F2Tunables.clear_for_test()
	Juice.reset()
	Juice._left = 0
	Juice._total = 0


func after_test() -> void:
	F2Tunables.end_test()


func test_a_beam_release_draws_nothing_over_the_world() -> void:
	Juice.register_f2()
	F2Tunables.set_value(&"r12c_impact_frames", true)  # Run 18: OFF by default (GG); the clean beam path is pinned with the row ON
	assert_bool(Juice.impact_frame(0, 1.0, &"beam")).is_true()
	assert_int(Juice.showing()).is_equal(0)
	assert_str(String(Juice.log.back()["kind"])).is_equal("impact_beam_clean")
	assert_bool(Juice._rect == null or not is_instance_valid(Juice._rect) or not Juice._rect.visible).is_true()


func test_the_impact_shader_keeps_dark_pixels() -> void:
	var sh: Shader = load(Juice.SHADER_PATH) as Shader
	assert_str(sh.code).contains("uniform bool keep_dark = true")
	assert_str(sh.code).contains("(outside || (keep_dark && !bright)) ? vec4(raw, 1.0)")


func test_a_real_laser_shot_asks_for_no_overlay() -> void:
	var spec: BeamSpec = BeamSpec.new()
	spec.look_id = &"bow_laser_a"
	spec.max_len_px = 200.0
	spec.life_f = 6
	spec.power = 1.0
	var holder: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(holder)
	var b: Beam = Beam.fire(holder, Vector2(100, 100), Vector2.RIGHT, spec)
	assert_object(b).is_not_null()
	assert_int(Juice.showing()).is_equal(0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_int(Juice.showing()).is_equal(0)
	if is_instance_valid(b):
		b.end_now()
	await get_tree().physics_frame


## Windowed runs only (headless draws nothing): the mean brightness away from the beam on its first frame is not below the frame before.
func test_the_picture_is_not_darker_on_the_first_frame() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var before: Image = await _grab()
	var spec: BeamSpec = BeamSpec.new()
	spec.look_id = &"bow_laser_a"
	spec.max_len_px = 200.0
	spec.life_f = 6
	spec.power = 1.0
	var holder: Node2D = auto_free(Node2D.new()) as Node2D
	add_child(holder)
	Beam.fire(holder, Vector2(100, 100), Vector2.RIGHT, spec)
	var after: Image = await _grab()
	assert_float(_mean(after, Rect2i(0, 160, 640, 200))).is_greater_equal(_mean(before, Rect2i(0, 160, 640, 200)) - 0.004)


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _mean(img: Image, r: Rect2i) -> float:
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(r.position.y, mini(r.end.y, img.get_height()), 2):
		for x: int in range(r.position.x, mini(r.end.x, img.get_width()), 2):
			sum += img.get_pixel(x, y).get_luminance()
			n += 1
	return sum / float(maxi(n, 1))

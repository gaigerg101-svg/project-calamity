extends GdUnitTestSuite
## Run 52 W (docs/goal52/ROOM_AUDIT.md J-08): the Hall's 17 window-light pictures were built one per 40 ticks on the MAIN thread under the Forest (80-125 ms frames, ~13 s). SkyShaft.shaft_image is the
## pixel loop, pure; warm_async builds it on a worker thread and land_one uploads one finished picture a call. The picture is the same pixels either way, and `shaft_texture` finds a picture that is
## mid-build instead of making a second one.

const DROP: int = 120  # a small picture: the test must be quick (the Hall's is 438 px tall)
const TOP: int = 10
const BOTTOM: int = 34
const LEAN: int = 77  # not one of the Hall's lean steps, so the shared cache is never touched


func _key(lean: int) -> String:
	return "%d|%d|%d|%d" % [DROP, TOP, BOTTOM, lean]


func after_test() -> void:
	SkyShaft._tex_cache.erase(_key(LEAN))
	SkyShaft._tex_cache.erase(_key(LEAN + 1))
	SkyShaft._async.clear()


func test_the_texture_is_the_pure_image() -> void:
	var img: Image = SkyShaft.shaft_image(DROP, TOP, BOTTOM, LEAN)
	var tex: Texture2D = SkyShaft.shaft_texture(DROP, TOP, BOTTOM, LEAN)
	assert_int(tex.get_width()).is_equal(img.get_width())
	assert_int(tex.get_height()).is_equal(img.get_height())
	assert_bool(tex.get_image().get_data() == img.get_data()).override_failure_message("shaft_texture no longer shows shaft_image's pixels").is_true()
	assert_bool(SkyShaft.shaft_texture(DROP, TOP, BOTTOM, LEAN) == tex).override_failure_message("a second ask built a second texture").is_true()


func test_a_worker_thread_builds_the_same_picture() -> void:
	var want: Image = SkyShaft.shaft_image(DROP, TOP, BOTTOM, LEAN + 1)
	SkyShaft.warm_async(DROP, TOP, BOTTOM, LEAN + 1)
	assert_bool(SkyShaft._async.has(_key(LEAN + 1))).is_true()
	SkyShaft.warm_async(DROP, TOP, BOTTOM, LEAN + 1)  # asked twice: one build
	assert_int(SkyShaft._async.size()).is_equal(1)
	var t0: int = Time.get_ticks_msec()
	var guard: int = 0
	while SkyShaft.land_one() and Time.get_ticks_msec() - t0 < 8000:  # wall time: a headless frame is microseconds, the worker needs milliseconds
		guard += 1
		await get_tree().physics_frame
	assert_bool(SkyShaft._async.is_empty()).override_failure_message("the worker build never landed: guard %d async %s cache %s" % [guard, str(SkyShaft._async.keys()), str(SkyShaft._tex_cache.get(_key(LEAN + 1), null))]).is_true()
	var tex: Texture2D = SkyShaft._tex_cache.get(_key(LEAN + 1), null) as Texture2D
	assert_object(tex).is_not_null()
	assert_bool(tex.get_image().get_data() == want.get_data()).override_failure_message("the worker's picture differs from the main thread's").is_true()


func test_shaft_texture_takes_a_build_in_flight() -> void:
	SkyShaft.warm_async(DROP, TOP, BOTTOM, LEAN)
	var tex: Texture2D = SkyShaft.shaft_texture(DROP, TOP, BOTTOM, LEAN)
	assert_object(tex).is_not_null()
	assert_bool(SkyShaft._async.is_empty()).override_failure_message("shaft_texture started a second build beside the one in flight").is_true()

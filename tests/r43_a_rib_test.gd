extends GdUnitTestSuite
## Run 43 A: the Rib Gate's Fortress is SMALLER and HAZIER with the sky rebuilt behind it (tools/r43a/ribgate_fort.py): art/arenas/snow/join/sky_cool.png against the saved Run 42 picture (art/wip/r43a/ribgate/orig_sky_cool.png).
## The old picture has the big dark mesa and fortress (many #1d1b29 / #292636 pixels in the box x 400-660, y 90-250); the new one has few, and still uses only the sky's 9-colour ramp.

const NEW: String = "res://art/arenas/snow/join/sky_cool.png"
const OLD: String = "res://art/wip/r43a/ribgate/orig_sky_cool.png"
const RAMP: Array[String] = ["#1d1b29", "#292636", "#383345", "#4b4357", "#5f5465", "#75646f", "#8d7578", "#a58983", "#bd9d8a"]


func _dark(img: Image) -> int:
	var n: int = 0
	for y: int in range(90, 250):
		for x: int in range(400, 660):
			var c: Color = img.get_pixel(x, y)
			if c.is_equal_approx(Color("#1d1b29")) or c.is_equal_approx(Color("#292636")):
				n += 1
	return n


func test_the_old_fortress_was_a_big_dark_mass_and_the_new_sky_has_a_small_hazy_one() -> void:
	var new_img: Image = (load(NEW) as Texture2D).get_image()
	var old_img: Image = Image.load_from_file(ProjectSettings.globalize_path(OLD))
	assert_vector(Vector2(new_img.get_width(), new_img.get_height())).is_equal(Vector2(768, 372))
	assert_int(_dark(old_img)).override_failure_message("the saved Run 42 picture lost its big dark Fortress").is_greater(3000)
	assert_int(_dark(new_img)).override_failure_message("the new sky still has a big dark mass: %d" % _dark(new_img)).is_less(900)


func test_the_new_sky_uses_only_the_skys_nine_colours() -> void:
	var img: Image = (load(NEW) as Texture2D).get_image()
	var ok: Array[Color] = []
	for h: String in RAMP:
		ok.append(Color(h))
	var bad: int = 0
	for y: int in img.get_height():
		for x: int in img.get_width():
			var c: Color = img.get_pixel(x, y)
			var found: bool = false
			for k: Color in ok:
				if c.is_equal_approx(k):
					found = true
					break
			if not found:
				bad += 1
	assert_int(bad).is_equal(0)

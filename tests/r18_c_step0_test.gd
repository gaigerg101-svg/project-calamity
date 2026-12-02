extends GdUnitTestSuite
## Run 18 lane C, Step 0 (GG's screenshots after Run 17, docs/art_ref/gg_playtest_r17/), one test each:
##   - 03_sky_opening: no "PLAYTEST: MANA" line on screen; no white side bars (the big side speed lines are off); no purple box (the
##     opening's falling target and its ember wear a drawn skin);
##   - 04_landing_room: no floating plank and no grey crate block (every block in the landing room stands on the floor or is a wall);
##   - 07/08 Cloister rectangles, 09/10 Fall posts, every converted backdrop: no Run 17 converted layer is in the build (they live in
##     art/wip/converted_r17/, which Godot ignores).

const LANDING: String = "res://rooms/showcase/landing.tscn"
## Every layer Run 17 made from a mock-up (tools/r17c/*: bg_convert, hall_art, cloister_art, sky_art, fall_art, fall_clouds_conv, ground_art,
## intro_art). None may come back under art/arenas/.
const CONVERTED: Array[String] = ["chamber/s0/far", "chamber/s0/fg", "chamber/s0/mid_near", "chamber/s1/mid_near", "chamber/s2/far",
		"chamber/s2/mid_near", "ledge/s0/mid_far", "ledge/s0/mid_near", "ledge/s1/mid_near", "ledge/s2/mid_near", "shared/s0/far",
		"shared/s1/far", "shared/s2/far", "shared/s3/far", "fall/ground/bottom", "landing/far", "opening/sky", "fall/strip/b1_landmark",
		"fall/strip/b4_filler_a", "fall/clouds/c0_0", "fall/clouds/c2_2"]

var _room: Node


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null


func test_no_playtest_cheat_line_on_screen() -> void:
	var src: String = FileAccess.get_file_as_string("res://game/ui/menus/playtest_menu.gd")
	assert_bool(src.contains("\"PLAYTEST: \"")).is_false()


func test_no_side_speed_bars_in_the_sky() -> void:
	var sky: FallSky = FallSky.new()
	add_child(sky)
	sky.speed = 1.0
	sky.wind = 1.0
	sky.calm = false
	assert_int(sky.side_line_count()).is_equal(0)
	sky.side_lines = true
	assert_int(sky.side_line_count()).is_greater(0)  # the switch still works, it is just off
	sky.queue_free()


func test_the_opening_target_is_drawn_not_a_box() -> void:
	assert_bool(ResourceLoader.exists(OpeningFall.DRUM_PNG)).is_true()
	var tex: Texture2D = load(OpeningFall.DRUM_PNG) as Texture2D
	var img: Image = tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y: int in img.get_height():
		for x: int in img.get_width():
			var a: float = img.get_pixel(x, y).a
			assert_bool(a == 0.0 or a == 1.0).is_true()  # zero-mixel: alpha 0 or 255
	var src: String = FileAccess.get_file_as_string("res://rooms/finale/opening.gd")
	assert_int(src.count("skin = load(DRUM_PNG)")).is_equal(2)  # the falling target and the ember


func test_the_landing_room_has_no_floating_plank_or_crate() -> void:
	_room = (load(LANDING) as PackedScene).instantiate()
	get_tree().root.add_child(_room)
	await get_tree().physics_frame
	var rects: Array[Rect2] = _room.get(&"block_rects")
	assert_int(rects.size()).is_greater(0)
	var floor_y: float = float(_room.get(&"FLOOR_Y"))
	for r: Rect2 in rects:
		var is_floor: bool = is_equal_approx(r.position.y, floor_y)
		var is_wall: bool = is_equal_approx(r.position.y, 0.0) and r.size.x <= 32.0
		assert_bool(is_floor or is_wall).override_failure_message("a floating block: %s" % r).is_true()


func test_no_converted_layer_is_in_the_build() -> void:
	# a new original layer may take a converted one's path; it must never BE the converted picture, and it must name its maker
	var prov: Dictionary = {}
	if FileAccess.file_exists("res://art/kit/provenance.json"):
		prov = JSON.parse_string(FileAccess.get_file_as_string("res://art/kit/provenance.json")) as Dictionary
	for p: String in CONVERTED:
		var live: String = "res://art/arenas/%s.png" % p
		if not FileAccess.file_exists(live):
			continue
		var old: String = "res://art/wip/converted_r17/%s.png" % p
		assert_str(FileAccess.get_md5(live)).override_failure_message("converted layer back in the build: " + p).is_not_equal(FileAccess.get_md5(old))
		assert_bool(prov.has("art/arenas/%s.png" % p)).override_failure_message("a layer with no maker: " + p).is_true()
	assert_bool(FileAccess.file_exists("res://art/wip/converted_r17/.gdignore")).is_true()

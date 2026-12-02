extends GdUnitTestSuite
## Run 37 lane A (docs/goal37/SNOW_LOOK_RULES.md S2-S8): the Snow's look: SnowLook (the sky's cooling by camera x, the play pictures), SnowFall (3 depths, wind, gust), SnowAurora (the sky, lit_at),
## SnowLights (sources: lantern / fire / ichor), the F2 rows, and the config. A fake room stands in for W's SnowRoom (it only needs `gust`, `wind`, `rd`, `chunks_host`, `hero`).

class FakeRoom extends Node2D:
	var gust: float = 0.0
	var wind: float = 0.0
	var rd: Dictionary = {}
	var chunks_host: Node2D = null
	var hero: Node2D = null
	var cam: Camera2D = null


var _room: FakeRoom = null
var _cam: Camera2D = null


func before_test() -> void:
	F2Tunables.clear_for_test()
	SnowLook.register_f2()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.free()
	_room = null
	_cam = null
	SnowAurora.instance = null
	F2Tunables.end_test()


func _make(cam_x: float, rd: Dictionary = {}) -> void:
	_room = FakeRoom.new()
	_room.rd = rd
	_room.chunks_host = Node2D.new()
	_room.add_child(_room.chunks_host)
	_room.hero = Node2D.new()
	_room.add_child(_room.hero)
	_cam = Camera2D.new()
	_cam.position = Vector2(cam_x, 140.0)
	_room.add_child(_cam)
	_room.cam = _cam
	get_tree().root.add_child(_room)
	_cam.make_current()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func test_the_four_f2_rows_are_registered_in_setup() -> void:
	for id: StringName in [&"r37a_snow_look", &"r37a_snowfall", &"r37a_snow_aurora", &"r37a_snow_light"]:
		assert_bool(F2Tunables.has(id)).override_failure_message("F2 row %s must be registered by SnowLook.register_f2" % id).is_true()


func test_key_value_is_linear_between_keys_and_clamped() -> void:
	var keys: Array = [[500.0, 0.0], [2500.0, 1.0]]
	assert_float(SnowLook.key_value(keys, 0.0)).is_equal(0.0)
	assert_float(SnowLook.key_value(keys, 1500.0)).is_equal_approx(0.5, 0.0001)
	assert_float(SnowLook.key_value(keys, 9999.0)).is_equal(1.0)
	assert_float(SnowLook.key_value([], 5.0)).is_equal(0.0)


func test_the_cool_sky_dissolves_over_the_warm_one_by_the_cameras_x_in_whole_steps() -> void:
	_make(0.0)
	var holder: Node2D = Node2D.new()
	holder.name = "Band_sky_0"
	_room.add_child(holder)
	var warm: Sprite2D = Sprite2D.new()
	warm.name = "trail_sky_warm"
	var cool: Sprite2D = Sprite2D.new()
	cool.name = "trail_sky_cool"
	holder.add_child(warm)
	holder.add_child(cool)
	var look: SnowLook = SnowLook.build(_room, _cam, "trail")
	await _frames(3)
	assert_float(look.sky_level).is_equal(0.0)  # x 0: all warm
	assert_object(cool.material).is_not_null()
	_cam.position.x = 1550.0  # halfway through the keys [[500, 0], [2600, 1]]
	await _frames(3)
	assert_float(look.sky_level).is_between(0.4, 0.6)
	assert_float(fmod(look.sky_level * 16.0, 1.0)).is_equal_approx(0.0, 0.0001)  # a whole step of 16
	_cam.position.x = 5000.0
	await _frames(3)
	assert_float(look.sky_level).is_equal(1.0)


func test_snowfall_three_depths_calm_then_thicker_in_a_gust() -> void:
	_make(300.0)
	var fall: SnowFall = SnowFall.build(_room, _cam)
	assert_object(fall).is_not_null()
	await _frames(4)
	assert_int(fall.get_child_count()).is_equal(3)
	assert_int((fall.get_child(0) as Node2D).z_index).is_equal(-90)
	assert_int((fall.get_child(1) as Node2D).z_index).is_equal(-70)
	assert_int((fall.get_child(2) as Node2D).z_index).is_equal(25)
	var calm: PackedInt32Array = fall.active.duplicate()
	assert_int(calm[0]).is_greater(calm[1])  # far is the dense one
	assert_int(calm[1]).is_greater(calm[2])  # near is sparse
	_room.gust = 1.0
	_room.wind = 0.8
	await _frames(3)
	for i: int in 3:
		assert_int(fall.active[i]).is_greater(calm[i])
	assert_float(fall.wind).is_equal_approx(0.8, 0.0001)
	assert_float(fall.gust).is_equal_approx(1.0, 0.0001)


func test_flake_colours_never_pass_luma_146() -> void:
	var depths: Array = CombatConfig.section("r37a_snow").get("depths", []) as Array
	assert_int(depths.size()).is_equal(3)
	for d: Variant in depths:
		var c: Color = Color(str((d as Dictionary).get("colour", "ffffff")))
		assert_float((0.299 * c.r + 0.587 * c.g + 0.114 * c.b) * 255.0).is_less(146.5)


func test_snowfall_off_builds_nothing() -> void:
	F2Tunables.set_value(&"r37a_snowfall", false)
	_make(300.0)
	assert_object(SnowFall.build(_room, _cam)).is_null()


func test_aurora_level_follows_the_scene_keys_and_lit_at_is_in_flat_steps() -> void:
	_make(0.0)
	var a: SnowAurora = SnowAurora.build(_room, _cam, "ridge")
	assert_object(a).is_not_null()
	await _frames(3)
	assert_float(a.level).is_equal(0.0)  # the Waystation's start: no aurora yet
	assert_float(SnowAurora.lit_at(Vector2(100.0, 0.0))).is_equal(0.0)
	_cam.position.x = 3000.0
	await _frames(3)
	assert_float(a.level).is_greater_equal(0.95)  # keys [[1500, 0.95], [7680, 1.0]]
	var seen: Dictionary = {}
	for x: int in range(0, 4000, 37):
		var v: float = SnowAurora.lit_at(Vector2(float(x), 0.0))
		assert_float(fmod(v * 3.0, 1.0)).is_less(0.0001).override_failure_message("lit_at must be in thirds, got %f" % v)
		seen[snappedf(v, 0.01)] = true
	assert_int(seen.size()).is_greater(1)  # the folds vary along x (the Wisp is seen inside them)
	assert_object(a.rect.material).is_not_null()
	assert_int(a.rect.z_index).is_equal(-94)


func test_aurora_off_builds_nothing_and_lit_at_is_zero() -> void:
	F2Tunables.set_value(&"r37a_snow_aurora", false)
	_make(3000.0)
	assert_object(SnowAurora.build(_room, _cam, "ridge")).is_null()
	assert_float(SnowAurora.lit_at(Vector2(3000.0, 0.0))).is_equal(0.0)


func test_lights_make_one_light_per_source_kind_that_reach_the_pictures_only() -> void:
	var rd: Dictionary = {"lights": [{"kind": "lantern", "x": 300.0, "y": 280.0}, {"kind": "ichor", "x": 400.0, "y": 314.0, "w": 240}, {"kind": "fire", "x": 320.0, "y": 290.0}]}
	_make(320.0, rd)
	var sl: SnowLights = SnowLights.build(_room, _cam, "ridge")
	assert_object(sl).is_not_null()
	await _frames(4)
	assert_int(sl.lights.size()).is_equal(3)
	var kinds: Dictionary = {}
	for l: PointLight2D in sl.lights:
		assert_int(l.range_item_cull_mask).is_equal(SnowLights.ROOM_MASK)  # pictures only: never the hero, an enemy or a danger mark
		kinds[String(l.get_meta(&"kind"))] = l
	assert_bool(kinds.has("lantern") and kinds.has("ichor") and kinds.has("fire")).is_true()
	var ich: PointLight2D = kinds["ichor"] as PointLight2D
	assert_int(ich.texture.get_width()).is_greater_equal(240)  # a flat capsule pool as wide as the seam, never a disc
	assert_int(ich.texture.get_height()).is_less(ich.texture.get_width() / 4)
	assert_int(sl.on_screen).is_less_equal(int(CombatConfig.section("r37a_light").get("max_on_screen", 12)))


func test_lights_off_builds_nothing() -> void:
	F2Tunables.set_value(&"r37a_snow_light", false)
	_make(320.0, {"lights": [{"kind": "lantern", "x": 300.0, "y": 280.0}]})
	assert_object(SnowLights.build(_room, _cam, "trail")).is_null()


func test_the_painted_bands_exist_and_are_pixel_clean() -> void:
	for scene: String in ["trail", "ridge"]:
		for band: String in ["sky_warm", "sky_cool", "far", "mid", "near"]:
			var path: String = "res://art/arenas/snow/%s/%s.png" % [scene, band]
			assert_bool(ResourceLoader.exists(path)).override_failure_message("missing " + path).is_true()
			var img: Image = (load(path) as Texture2D).get_image()
			var bad: int = 0
			for y: int in range(0, img.get_height(), 9):
				for x: int in range(0, img.get_width(), 7):
					var a: float = img.get_pixel(x, y).a
					if a > 0.0 and a < 1.0:
						bad += 1
			assert_int(bad).override_failure_message("%s has translucent pixels (zero-mixel: alpha is 0 or 1)" % path).is_equal(0)

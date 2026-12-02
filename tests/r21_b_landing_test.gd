extends GdUnitTestSuite
## Run 21 lane B (P3): the landing room: six different bays on its far wall (no two neighbours alike, measured), the floor drawn from the
## flagstone strip, the pit a picture of broken stone (Run 22 C1: the OFF side is retired).

const ROOM: String = "res://rooms/showcase/landing.tscn"
const FAR: String = "res://art/arenas/landing/far_r21.png"  ## the bays (rows 90-268) are the same in far_r22.png
const FAR_R22: String = "res://art/arenas/landing/far_r22.png"

var _room: Node2D


func before_test() -> void:
	F2Tunables.clear_for_test()
	HeroHud.enabled = false
	GameState.reset()


func after_test() -> void:
	if is_instance_valid(_room):
		_room.get_parent().remove_child(_room)
		_room.queue_free()
	_room = null
	HeroHud.enabled = true
	F2Tunables.end_test()


func _load() -> void:
	_room = (load(ROOM) as PackedScene).instantiate() as Node2D
	_room.name = "World"
	get_tree().root.add_child(_room)
	await get_tree().physics_frame


## The six bays (x 20 + k * 160, 120 wide, rows 90-268): each differs from its neighbour by a mean luminance gap per pixel (Run 20 far.png:
## 0.011 for every pair, one bay copy-pasted; Run 21: 0.05-0.08).
func test_no_two_neighbouring_bays_alike() -> void:
	var img: Image = (load(FAR) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var diffs: Array[float] = []
	for k: int in 5:
		var sum: float = 0.0
		var n: int = 0
		for y: int in range(90, 268, 2):
			for x: int in range(0, 120, 2):
				var a: Color = img.get_pixel(20 + k * 160 + x, y)
				var b: Color = img.get_pixel(20 + (k + 1) * 160 + x, y)
				sum += absf(a.get_luminance() - b.get_luminance())
				n += 1
		diffs.append(sum / float(n))
	print("R21B BAYS: neighbour differences %s" % str(diffs))
	for d: float in diffs:
		assert_float(d).is_greater(0.03)  # 3x Run 20's copy-paste (0.011); the door next to the lancet (both dark) measures 0.042


func test_the_room_draws_floor_far_and_pit() -> void:
	await _load()
	var bd: IntroBackdrop = _room.find_child("IntroBackdrop", true, false) as IntroBackdrop
	assert_str(bd.texture.resource_path).is_equal(FAR_R22)  # Run 22 C: the lighter fight band is the default
	var pit: Node = _room.find_child("PitArt", true, false)
	assert_bool(pit is Sprite2D).is_true()
	var floors: int = 0
	for c: Node in _room.get_children():
		if c.get(&"floor_tex") != null:
			floors += 1
	assert_int(floors).is_equal(2)


## Run 22 C (P0): the wainscot behind the fighters is a lighter step, and OFF gives Run 21's plate back (measured: the band's mean luminance).
func test_the_fight_band_is_a_lighter_step_and_off_gives_run_21_back() -> void:
	var old_l: float = _band_lum(FAR)
	var new_l: float = _band_lum(FAR_R22)
	print("R22C BAND: mean luminance rows 268-320 %.1f -> %.1f" % [old_l, new_l])
	assert_float(new_l).is_greater(old_l * 1.5)
	F2Tunables.set_value(&"r22c_landing_band", false)
	await _load()
	var bd: IntroBackdrop = _room.find_child("IntroBackdrop", true, false) as IntroBackdrop
	assert_str(bd.texture.resource_path).is_equal(FAR)


func _band_lum(path: String) -> float:
	var img: Image = (load(path) as Texture2D).get_image()
	img.convert(Image.FORMAT_RGBA8)
	var sum: float = 0.0
	var n: int = 0
	for y: int in range(268, 320, 2):
		for x: int in range(0, 960, 4):
			sum += img.get_pixel(x, y).get_luminance()
			n += 1
	return sum / float(n) * 255.0

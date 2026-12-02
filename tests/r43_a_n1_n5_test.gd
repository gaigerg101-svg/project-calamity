extends GdUnitTestSuite
## Run 43 A, N1 + N5 (the Snow's second rock and the varied ruins).
## N1: the S5 ridge's rock is frost-shattered blocks with pale ice veins (tools/r43a/rock2.py, PixelLab pictures), not one strata slab: the play pictures are DARKER than the original strata
## (art/wip/r43a/orig_ridge, the Run 42 pictures: the test is red on them), carry the palest step as vein cores, never a bright snow value, alpha 0/255.
## N5: tools/r37a/snow_play.py places a ruin every ~400 px on the Trail (kinds vary, the half gateway stands once per 5600 px, none in the Waystation) and writes data/snow/ruins_r43_trail.json.

const RIDGE: String = "res://art/arenas/snow/ridge/play/ridge_r38_%d.png"
const ORIG: String = "res://art/wip/r43a/orig_ridge/ridge_r38_%d.png"
const VEIN: Color = Color("#8f8aa0")  # an ice vein's 1 px core (the Snow's palest step); the old strata used it only for lit lips


func _stats(tpl: String, chunks: Array[int]) -> Dictionary:
	var luma: float = 0.0
	var n: int = 0
	var vein: int = 0
	for c: int in chunks:
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(tpl % c))
		for y: int in im.get_height():
			for x: int in im.get_width():
				var px: Color = im.get_pixel(x, y)
				if px.a < 0.5:
					continue
				luma += px.get_luminance()
				n += 1
				if px.is_equal_approx(VEIN):
					vein += 1
	return {"luma": luma / float(maxi(n, 1)), "vein": vein}


func test_the_ridge_rock_is_darker_blocks_with_ice_veins_and_the_old_strata_is_not() -> void:
	var live: Dictionary = _stats(RIDGE, [5, 6, 7, 8, 9])
	var old: Dictionary = _stats(ORIG, [5, 6, 7, 8, 9])
	# ledge faces are DARKER than the strata they replace (the lead's value order: ground darker than the band behind it)
	assert_float(float(live["luma"])).override_failure_message("rock luma %s not darker than the old %s" % [live["luma"], old["luma"]]).is_less(float(old["luma"]) - 0.02)
	# Run 44 A (NEXT 3): the vein stamps are 76 px windows (03fab3cd1: the biggest read as bare twigs), so fewer cores than Run 43's first stamps: the floor is an absolute count
	assert_int(int(live["vein"])).override_failure_message("too few ice-vein cores: live %d (old strata %d)" % [live["vein"], old["vein"]]).is_greater(2000)


func test_the_rock_is_zero_mixel_and_never_bright_snow() -> void:
	for c: int in [4, 7, 10]:
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(RIDGE % c))
		var bright: int = 0
		for y: int in im.get_height():
			for x: int in im.get_width():
				var px: Color = im.get_pixel(x, y)
				assert_bool(px.a == 0.0 or px.a == 1.0).override_failure_message("alpha %s at %d,%d" % [px.a, x, y]).is_true()
				if px.a > 0.5 and px.get_luminance() > 0.62:
					bright += 1
		assert_int(bright).override_failure_message("chunk %d: %d px brighter than snow" % [c, bright]).is_less(400)


func test_the_trail_ruins_vary_and_the_gateway_is_rare() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/ruins_r43_trail.json")) as Dictionary
	var placed: Array = d.get("placed", []) as Array
	var kinds: Dictionary = {}
	var gates: Array[int] = []
	for p: Variant in placed:
		var a: Array = p as Array
		kinds[String(a[0])] = true
		if String(a[0]) == "gate":
			gates.append(int(a[1]))
		assert_int(int(a[1])).override_failure_message("a ruin in the Waystation-free start: x %d" % int(a[1])).is_greater_equal(400)
	assert_int(placed.size()).is_greater_equal(8)
	assert_int(kinds.size()).override_failure_message("kinds %s" % [kinds.keys()]).is_greater_equal(4)
	for i: int in range(1, gates.size()):
		assert_int(gates[i] - gates[i - 1]).override_failure_message("two half gateways %d px apart" % (gates[i] - gates[i - 1])).is_greater_equal(1280)

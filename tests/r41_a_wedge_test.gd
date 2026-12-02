extends GdUnitTestSuite
## Run 41 A: the S5 wedge (Run 40's final Snow walk was stuck 3 s at (4094, 255) and (4098, 269) twice). A short block between two deep pits had BOTH faces tiered with undercut lips, and the
## talus ramps rooted in it met those faces under an overhang: a notch a body 11 x 45 px walks into and cannot leave. The block's faces now only step OUTWARD going down (no lip, no talus), and
## the arena cub's ledge (E's ask) has a right face of soffits only (nothing the cub can stand or land on). The full proof is tools/r41a/clearance.py (the polygon check: stand spots, closed
## pockets, lip ends over every surface of a piece); this suite pins the structure that makes the wedge impossible, on the layout data the chunks and the painter are written from.

const RIDGE: String = "res://data/snow/ridge_r38.json"


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _load() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RIDGE)) as Dictionary


## A face going DOWN (a list of [x, y], y increasing) steps only outward: for the right cap x never decreases, for the left cap x never increases (down to `until_y`).
func _outward_only(face: Array, side: String, until_y: float) -> bool:
	var px: float = INF
	for p: Variant in face:
		var pt: Array = p as Array
		if float(pt[1]) > until_y:
			break
		if px != INF:
			if side == "r" and float(pt[0]) < px - 0.5:
				return false
			if side == "l" and float(pt[0]) > px + 0.5:
				return false
		px = float(pt[0])
	return true


## A face that steps only INWARD going down (every shelf a soffit): right cap x never increases, down to `until_y`.
func _soffits_only(face: Array, until_y: float) -> bool:
	var px: float = INF
	for p: Variant in face:
		var pt: Array = p as Array
		if float(pt[1]) > until_y:
			break
		if px != INF and float(pt[0]) > px + 0.5:
			return false
		px = float(pt[0])
	return true


## Every ground polyline of at most 200 px whose two ends are the near walls of two adjacent deep pits (the short block between them): [index, ...].
func _short_blocks(d: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var pits: Array = d["pits"] as Array
	var ground: Array = d["ground"] as Array
	for k: int in ground.size():
		var pl: Array = ground[k] as Array
		if pl.size() < 3:
			continue
		var x0: float = float((pl[0] as Array)[0])
		var x1: float = float((pl[pl.size() - 1] as Array)[0])
		if x1 - x0 > 200.0:
			continue
		var left_ok: bool = false
		var right_ok: bool = false
		for pit: Variant in pits:
			var pr: Array = pit as Array
			if float(pr[2]) - float(pr[3]) < 150.0:
				continue
			if absf(float(pr[1]) - x0) <= 8.0:
				left_ok = true
			if absf(float(pr[0]) - x1) <= 8.0:
				right_ok = true
		if left_ok and right_ok:
			out.append(k)
	return out


func test_short_blocks_flare_outward_and_have_no_talus() -> void:
	var d: Dictionary = _load()
	var blocks: Array[int] = _short_blocks(d)
	assert_int(blocks.size()).is_greater_equal(1)  # the S5 block at x 4010-4110 at least
	var ground: Array = d["ground"] as Array
	var caps: Array = d["caps"] as Array
	for k: int in blocks:
		var pl: Array = ground[k] as Array
		var cp: Dictionary = caps[k] as Dictionary
		assert_bool(_outward_only(cp["l"] as Array, "l", 320.0)).is_true()
		assert_bool(_outward_only(cp["r"] as Array, "r", 320.0)).is_true()
		var bx0: float = float((pl[0] as Array)[0])
		var bx1: float = float((pl[pl.size() - 1] as Array)[0])
		for g: Variant in ground:  # a 2-point polyline (a talus ramp) rooted inside the block is the wedge
			var gp: Array = g as Array
			if gp.size() == 2:
				var a: float = float((gp[0] as Array)[0])
				var b: float = float((gp[1] as Array)[0])
				assert_bool(maxf(a, b) > bx0 + 4.0 and minf(a, b) < bx1 - 4.0).is_false()


func test_the_checker_fails_on_the_old_faces() -> void:
	# Run 40's block faces (read off data/snow/ridge_r38.json at e2a90cce5): the right face steps IN under a lip (x 4105 -> 4093 -> 4088) and out again (4099): red.
	var old_r: Array = [[4103, 180], [4112, 185], [4110, 202], [4100, 206], [4105, 251], [4093, 256], [4088, 280], [4099, 283], [4091, 309]]
	var old_l: Array = [[4016, 176], [4029, 180], [4027, 197], [4041, 200], [4036, 238], [4027, 245], [4022, 268]]
	assert_bool(_outward_only(old_r, "r", 320.0)).is_false()
	assert_bool(_outward_only(old_l, "l", 320.0)).is_false()


func test_the_cub_ledge_right_face_is_soffits_only() -> void:
	var d: Dictionary = _load()
	var ground: Array = d["ground"] as Array
	var caps: Array = d["caps"] as Array
	var found: int = -1
	for k: int in ground.size():
		var pl: Array = ground[k] as Array
		var last: Array = pl[pl.size() - 1] as Array
		# the ledge: a polyline that ends 96 px above the arena's plates (its end y is the plates' y - 96)
		if absf(float(last[0]) - 3650.0) <= 8.0 and float(last[1]) < 60.0:
			found = k
	assert_int(found).is_greater_equal(0)
	var cp: Dictionary = caps[found] as Dictionary
	var last_pt: Array = (ground[found] as Array)[(ground[found] as Array).size() - 1] as Array
	assert_bool(_soffits_only(cp["r"] as Array, float(last_pt[1]) + 96.0)).is_true()
	# the top is level and at least 120 px wide: E's cub ledge (hero >= 96 px over the plates, a place to stand)
	var top: Array = ground[found] as Array
	var wide: float = float(last_pt[0])
	var lo: float = wide
	for p: Variant in top:
		var pt: Array = p as Array
		if absf(float(pt[1]) - float(last_pt[1])) <= 4.0:
			lo = minf(lo, float(pt[0]))
	assert_float(wide - lo).is_greater_equal(120.0)
	# the plates start where the ledge ends: nothing stands under it (E: nothing on thin ice but walkers keep to ground)
	var first_plate: float = INF
	for it: Variant in d["items"] as Array:
		var itd: Dictionary = it as Dictionary
		if str(itd.get("k", "")) == "thin_ice" and float(itd["x"]) > 3500.0 and float(itd["x"]) < 3800.0:
			first_plate = minf(first_plate, float(itd["x"]))
	assert_float(first_plate).is_greater_equal(float(last_pt[0]) - 2.0)


func test_the_first_and_second_shaft_icicles_fall_only_near_the_top_and_the_lip_has_a_checkpoint() -> void:
	# E's probe: the first shaft's icicles hit him 3 of 3 cold runs at the foot, 370 px under the root; the second shaft's checkpoint stands right under its two.
	var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/falls_r38.json")) as Dictionary
	var reaches: Array[float] = []
	for it: Variant in f["items"] as Array:
		var d: Dictionary = it as Dictionary
		if str(d.get("k", "")) == "icicle" and (float(d["y"]) > -100.0 or (float(d["y"]) < -1300.0 and float(d["y"]) > -1500.0)):
			reaches.append(float(d.get("reach", 420.0)))
	assert_int(reaches.size()).is_equal(4)
	for r: float in reaches:
		assert_float(r).is_less_equal(110.0)
	var ic_a: SnowIcicle = SnowIcicle.make({"len": 22})
	var ic_b: SnowIcicle = SnowIcicle.make({"len": 22, "reach": 110})
	assert_float(ic_a.reach).is_equal(420.0)  # every other icicle (and Run 37's files) keep the old reach
	assert_float(ic_b.reach).is_equal(110.0)
	ic_a.free()
	ic_b.free()
	var cps: Dictionary = {}
	for cp: Variant in f["checkpoints"] as Array:
		cps[str((cp as Dictionary)["id"])] = cp
	assert_bool(cps.has("cp_s3_5")).is_true()
	var c5: Dictionary = cps["cp_s3_5"] as Dictionary
	assert_float(float(c5["x"])).is_equal(742.0)
	for it: Variant in f["items"] as Array:  # no icicle sets itself off over the lip's checkpoint (an icicle hangs UNDER the lip: its root is below the checkpoint's feet)
		var d2: Dictionary = it as Dictionary
		if str(d2.get("k", "")) == "icicle" and absf(float(d2["x"]) - 742.0) <= 28.0:
			assert_bool(float(c5["y"]) - float(d2["y"]) > float(d2.get("len", 22))).is_false()

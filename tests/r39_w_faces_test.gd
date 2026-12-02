extends GdUnitTestSuite
## Run 39 W: the Snow's tall faces (docs/goal38/WORLD_RULES.md R9). GG, 20 Nov: "too square ... just going up vertically and horizontally". Every R38 ground polygon (the closed polygons the chunks
## collide with and the painter draws, free-end faces included) must have no vertical run over 48 px: a run of edges each leaning less than 0.2 dx per dy, summed. A ledge (a flat edge), a lean of
## 12 degrees or an overhang (an undercut that goes back under the lip) ends a run. The edges on a chunk's own cut (local x 0 or the chunk width) are joins, not faces. Run 37's own files are the
## proof the check can fail.

const PIECES: Array[String] = ["trail", "falls", "ridge", "mountain", "join"]
const MAX_RUN: float = 48.0
const LEAN: float = 0.2


func before_test() -> void:
	F2Tunables.clear_for_test()


func after_test() -> void:
	F2Tunables.end_test()


func _chunk_polys(path: String) -> Array:
	var ps: PackedScene = load(path) as PackedScene
	var node: Node = ps.instantiate()
	var out: Array = []
	var w: float = float(node.get("width"))
	var bottom: float = float(node.get("bottom"))
	for poly: PackedVector2Array in (node.get("ground") as Array):
		out.append({"poly": poly, "w": w, "bottom": bottom})
	node.free()
	return out


## The longest vertical run (px) and where, over one closed polygon.
func _longest_run(poly: PackedVector2Array, w: float, bottom: float) -> Vector3:
	var n: int = poly.size()
	var best: Vector3 = Vector3.ZERO  # run dy, x, y at its start
	var run: float = 0.0
	var dir: float = 0.0
	var start: Vector2 = Vector2.ZERO
	for k: int in range(2 * n):  # twice round, so a run that wraps the start is joined
		var a: Vector2 = poly[k % n]
		var b: Vector2 = poly[(k + 1) % n]
		var dy: float = b.y - a.y
		var dx: float = b.x - a.x
		var on_cut: bool = (absf(a.x) < 0.5 and absf(b.x) < 0.5) or (absf(a.x - w) < 0.5 and absf(b.x - w) < 0.5)
		var on_base: bool = a.y >= bottom - 0.5 and b.y >= bottom - 0.5
		var vertical: bool = absf(dy) > 0.5 and absf(dx) < LEAN * absf(dy) and not on_cut and not on_base
		if vertical and (run == 0.0 or signf(dy) == dir):
			if run == 0.0:
				start = a
			run += absf(dy)
			dir = signf(dy)
		else:
			run = 0.0
			dir = 0.0
			if vertical:
				start = a
				run = absf(dy)
				dir = signf(dy)
		if run > best.x:
			best = Vector3(run, start.x, start.y)
	return best


## [worst run, piece:chunk:x:y of it, count of runs over 48 px] over all R38 chunks of the pieces.
func _audit(suffix: String, pieces: Array[String]) -> Dictionary:
	var worst: float = 0.0
	var where: String = ""
	var bad: int = 0
	for piece: String in pieces:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s%s.json" % [piece, suffix])) as Dictionary
		for c: Variant in (d.get("chunks", []) as Array):
			var cd: Dictionary = c as Dictionary
			for e: Variant in _chunk_polys(String(cd["path"])):
				var ed: Dictionary = e as Dictionary
				var r: Vector3 = _longest_run(ed["poly"] as PackedVector2Array, float(ed["w"]), float(ed["bottom"]))
				if r.x > MAX_RUN:
					bad += 1
					if r.x > worst:
						worst = r.x
						where = "%s %s x%.0f y%.0f" % [piece, String(cd["id"]), r.y, r.z]
	return {"worst": worst, "where": where, "bad": bad}


func test_run_37s_ground_has_tall_vertical_faces_so_the_check_can_fail() -> void:
	var r: Dictionary = _audit("", PIECES)
	assert_int(int(r["bad"])).override_failure_message("Run 37's polygons should have vertical runs over %d px (the check must be able to fail)" % int(MAX_RUN)).is_greater(0)


func test_no_vertical_run_over_48_px_in_any_r38_ground_polygon() -> void:
	var r: Dictionary = _audit("_r38", PIECES)
	assert_int(int(r["bad"])).override_failure_message("%d polygons with a vertical run over %d px; worst %.0f px at %s" % [int(r["bad"]), int(MAX_RUN), float(r["worst"]), String(r["where"])]).is_equal(0)


## Every chunk polygon must still be a simple polygon (a face that folds over a chunk cut breaks the collision: the hero fell through the floor at the start of the trail in the first cut of this pass).
func test_every_r38_ground_polygon_is_simple_and_decomposes() -> void:
	var bad: Array[String] = []
	for piece: String in PIECES:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/snow/%s_r38.json" % piece)) as Dictionary
		for c: Variant in (d.get("chunks", []) as Array):
			var cd: Dictionary = c as Dictionary
			var k: int = 0
			for e: Variant in _chunk_polys(String(cd["path"])):
				var poly: PackedVector2Array = (e as Dictionary)["poly"] as PackedVector2Array
				if Geometry2D.triangulate_polygon(poly).is_empty() or Geometry2D.decompose_polygon_in_convex(poly).is_empty():
					bad.append("%s poly %d" % [String(cd["id"]), k])
				k += 1
	assert_array(bad).override_failure_message("polygons that do not triangulate or decompose: %s" % str(bad)).is_empty()

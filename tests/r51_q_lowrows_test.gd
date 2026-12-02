extends GdUnitTestSuite
## Run 51 lane Q: the floor guard's offline table (game/bosses/snow/r51/r51_q_lowrows.json, tools/r51q/lowrows.py) matches the sheets the game draws: every
## clip sheet with a "cell" in its JSON is in it at its size (a few new ones may wait: the guard reads those once), and every cell's lowest drawn row is the
## one the pixels have now: a sheet changed in place without re-running the tool fails here (then: python tools/r51q/lowrows.py). With the table the guard
## reads no sheet at run time.

const DIRS: Array[String] = ["res://assets/bosses/rimefang_r49/", "res://assets/bosses/rimefang_r50/", "res://assets/bosses/rimefang_r51/"]


func before_test() -> void:
	R51QFixes.clear_cache()


func after_test() -> void:
	R51QFixes.clear_cache()


func _table() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(R51QFixes.ROWS_PATH))
	return v as Dictionary if v is Dictionary else {}


func test_every_clip_sheet_is_in_the_table_at_its_size() -> void:
	var t: Dictionary = _table()
	assert_int(t.size()).is_greater(100)
	var missing: Array[String] = []
	for dir: String in DIRS:
		var d: DirAccess = DirAccess.open(dir)
		if d == null:
			continue
		for f: String in d.get_files():
			if not f.ends_with(".json"):
				continue
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + f))
			if not (j is Dictionary and (j as Dictionary).has("cell")):
				continue
			var png: String = dir + f.get_basename() + ".png"
			if not ResourceLoader.exists(png):
				continue
			var e: Dictionary = t.get(png, {}) as Dictionary
			var tex: Texture2D = load(png) as Texture2D
			if e.is_empty() or int(e.get("w", -1)) != tex.get_width() or int(e.get("h", -1)) != tex.get_height():
				missing.append(png.get_file())
	# a new sheet the table lacks is no fault (the guard reads it once at run time, 4-15 ms): it is listed so the table gets re-made; a stale row is (below)
	if not missing.is_empty():
		print("R51Q LOWROWS not in the table (python tools/r51q/lowrows.py): %s" % str(missing.slice(0, 20)))
	assert_int(missing.size()).override_failure_message("most clip sheets missing from the table: %s" % str(missing.slice(0, 20))).is_less(30)


func test_every_cell_row_matches_the_pixels() -> void:
	var t: Dictionary = _table()
	var wrong: Array[String] = []
	var n: int = 0
	for res: String in t.keys():
		var tex: Texture2D = load(res) as Texture2D
		if tex == null:
			continue
		var img: Image = tex.get_image()
		if img == null:
			continue
		if img.is_compressed():
			img.decompress()
		var e: Dictionary = t[res] as Dictionary
		if int(e.get("w", -1)) != img.get_width() or int(e.get("h", -1)) != img.get_height():
			continue  # a sheet re-made at another size: the guard ignores its rows (it reads that sheet once) until the table is re-made; not a wrong row
		for key: String in e.keys():
			if not key.contains("x"):
				continue
			var cw: int = int(key.get_slice("x", 0))
			var ch: int = int(key.get_slice("x", 1))
			var cells: Array = e[key] as Array
			var cols: int = img.get_width() / cw
			for i: int in cells.size():
				var reg: Rect2i = Rect2i((i % cols) * cw, (i / cols) * ch, cw, ch)
				var used: Rect2i = img.get_region(reg).get_used_rect()
				var want: int = -1 if used.size.y <= 0 else used.position.y + used.size.y - 1
				n += 1
				if int(cells[i]) != want:
					wrong.append("%s %s cell %d: table %d, pixels %d" % [res.get_file(), key, i, int(cells[i]), want])
	assert_int(n).is_greater(1000)
	assert_int(wrong.size()).override_failure_message("stale rows (run python tools/r51q/lowrows.py): %s" % str(wrong.slice(0, 12))).is_equal(0)


func test_the_guard_reads_no_sheet_it_has_a_row_for() -> void:
	var tex: Texture2D = load("res://assets/bosses/rimefang_r50/flight.png") as Texture2D
	var row: int = R51QFixes.lowest_row(tex, Rect2i(256, 0, 256, 176))
	assert_int(row).is_greater(0)
	assert_int(R51QFixes.reads.size()).override_failure_message("a sheet was read: %s" % str(R51QFixes.reads)).is_equal(0)

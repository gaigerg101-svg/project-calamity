extends GdUnitTestSuite
## Run 51 lane R item 1 (the 64-drawing cap lifted): a clip sheet may hold its drawings in ROWS (cols = texture width / cell.x, drawing i at
## column i % cols, row i / cols). A 100-drawing clip on two rows of 64 plays drawing 70 from row 2 (column 6), and every reader agrees:
## RimefangClips._parse keeps all 100 frames, region() cuts row 2, frame_at reaches it by its holds, and the pixels at that rect are drawing 70's.

const CW: int = 8
const CH: int = 6
const COLS: int = 64
const N: int = 100


func _sheet() -> ImageTexture:
	var img: Image = Image.create(COLS * CW, 2 * CH, false, Image.FORMAT_RGBA8)
	for i: int in N:
		var c: Color = Color8(i, 255 - i, (i * 7) % 256, 255)  # every drawing its own colour
		img.fill_rect(Rect2i((i % COLS) * CW, (i / COLS) * CH, CW, CH), c)
	return ImageTexture.create_from_image(img)


func _clip(tex: Texture2D) -> Dictionary:
	var holds: Array = []
	for i: int in N:
		holds.append(1 + (i % 2))
	var d: Dictionary = {"cell": [CW, CH], "frames": N, "holds": holds, "events": {"tell_end": 20, "strike_on": 20, "strike_off": 40, "recover_end": N - 1},
		"ground_y": CH - 1, "anchor_x": CW / 2, "kind": "motion"}
	return RimefangClips._parse(d, tex)


func test_two_row_clip_keeps_every_drawing() -> void:
	var c: Dictionary = _clip(_sheet())
	assert_int(int(c["frames"])).is_equal(N)
	assert_int((c["holds"] as PackedInt32Array).size()).is_equal(N)
	assert_int(int((c["events"] as Dictionary)[&"recover_end"])).is_equal(N - 1)


func test_drawing_70_plays_from_row_2() -> void:
	var tex: ImageTexture = _sheet()
	var c: Dictionary = _clip(tex)
	var r: Rect2 = RimefangClips.region(c, 70)
	assert_vector(r.position).is_equal(Vector2(float((70 % COLS) * CW), float(CH)))
	assert_vector(r.size).is_equal(Vector2(float(CW), float(CH)))
	# frame_at reaches drawing 70 by its holds (1, 2, 1, 2, ...): 35 pairs of 3 ticks = tick 105
	assert_int(RimefangClips.frame_at(c, 105)).is_equal(70)
	var px: Color = tex.get_image().get_pixel(int(r.position.x) + 1, int(r.position.y) + 1)
	assert_int(px.r8).is_equal(70)
	assert_int(px.g8).is_equal(255 - 70)


func test_one_row_clips_unchanged() -> void:
	# a Run 50 one-row strip: drawing 40 at x 40 * cell, row 0 (the old layout)
	var img: Image = Image.create(64 * CW, CH, false, Image.FORMAT_RGBA8)
	var c: Dictionary = RimefangClips._parse({"cell": [CW, CH], "frames": 64, "holds": [], "events": {}}, ImageTexture.create_from_image(img))
	assert_int(int(c["frames"])).is_equal(64)
	assert_vector(RimefangClips.region(c, 40).position).is_equal(Vector2(float(40 * CW), 0.0))
	# a JSON asking for more drawings than the sheet holds is still capped by the sheet
	var c2: Dictionary = RimefangClips._parse({"cell": [CW, CH], "frames": 90, "holds": [], "events": {}}, ImageTexture.create_from_image(img))
	assert_int(int(c2["frames"])).is_equal(64)


func test_every_rimefang_r51_sheet_is_one_row() -> void:
	# R3 (Q's frame times): a two-row sheet loads cold in 50-72 ms against 8-9 for one row: lane R ships one-row sheets (the reader keeps rows)
	var d: DirAccess = DirAccess.open("res://assets/bosses/rimefang_r51/")
	assert_object(d).is_not_null()
	var n: int = 0
	for f: String in d.get_files():
		if not f.ends_with(".json") or f == "index.json":
			continue
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/bosses/rimefang_r51/" + f)) as Dictionary
		var tex: Texture2D = load("res://assets/bosses/rimefang_r51/" + f.get_basename() + ".png") as Texture2D
		assert_int(tex.get_height()).override_failure_message(f + ": more than one row").is_equal(int((j["cell"] as Array)[1]))
		n += 1
	assert_int(n).is_greater(10)

extends GdUnitTestSuite
## Run 52 lane E: EnemyArt builds the flash and the aura of every drawing the first time an enemy is met. The byte versions (_r52_flash_of / _r52_aura_of: the RGBA8 bytes and the used rect)
## must give EXACTLY the images the shipped per-pixel loops (_flash_of / _aura_of) give: on synthetic edge cases (alpha 127 / 128 / 255, the ink colour with and without full alpha, an
## opaque pixel on every edge and corner, an empty cell, a full cell, a 1 x 1 cell) and on every drawing of two real sheets (a Run 51 sheet and an R52 sheet).

const AURA: Color = Color("c8a45a")


func _same(img: Image, what: String) -> void:
	assert_bool(EnemyArt._flash_of(img).get_data() == EnemyArt._r52_flash_of(img).get_data()).override_failure_message("flash differs: " + what).is_true()
	assert_bool(EnemyArt._aura_of(img, AURA).get_data() == EnemyArt._r52_aura_of(img, AURA).get_data()).override_failure_message("aura differs: " + what).is_true()


func test_synthetic_edge_cases() -> void:
	var img: Image = Image.create_empty(9, 7, false, Image.FORMAT_RGBA8)
	_same(img, "empty cell")
	img.fill(Color(0.3, 0.4, 0.5, 1.0))
	_same(img, "full cell")
	img.fill(Color(0, 0, 0, 0))
	for p: Vector2i in [Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 6), Vector2i(8, 6), Vector2i(4, 0), Vector2i(4, 6), Vector2i(0, 3), Vector2i(8, 3)]:
		img.set_pixel(p.x, p.y, Color(0.8, 0.2, 0.2, 1.0))  # every edge and corner
	_same(img, "edges and corners")
	var a: Image = Image.create_empty(9, 7, false, Image.FORMAT_RGBA8)
	a.set_pixel(2, 2, Color8(200, 100, 50, 127))  # a = 127: not opaque
	a.set_pixel(4, 2, Color8(200, 100, 50, 128))  # a = 128: opaque
	a.set_pixel(6, 2, Color8(11, 9, 18, 255))  # the ink colour, opaque: kept as it is
	a.set_pixel(2, 4, Color8(11, 9, 18, 200))  # the ink colour at a = 200: flashed
	a.set_pixel(4, 4, Color8(11, 9, 18, 100))  # a = 100: not opaque
	a.set_pixel(6, 4, Color8(255, 255, 255, 255))
	_same(a, "alpha thresholds and ink")
	var one: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	_same(one, "1 x 1 empty")
	one.set_pixel(0, 0, Color.WHITE)
	_same(one, "1 x 1 opaque")


func test_every_drawing_of_a_run51_sheet_and_an_r52_sheet() -> void:
	for jf: String in ["res://assets/enemies/snow/pilgrim/pilgrim.json", "res://assets/enemies_r52/snow/pilgrim/pilgrim.json", "res://assets/enemies_r52/snow/warden/warden.json"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(jf)) as Dictionary
		var sheets: Array = [[jf.get_basename() + ".png", d]]
		for ev: Variant in (d.get("extra", []) as Array):
			sheets.append([jf.get_base_dir() + "/" + String((ev as Dictionary).get("png", "")), ev])
		var n: int = 0
		for sh: Array in sheets:
			var meta: Dictionary = sh[1] as Dictionary
			var cl: Array = meta.get("cell", [64, 64]) as Array
			var cell: Vector2i = Vector2i(int(cl[0]), int(cl[1]))
			var sheet: Image = (load(sh[0] as String) as Texture2D).get_image()
			if sheet.is_compressed():
				sheet.decompress()
			sheet.convert(Image.FORMAT_RGBA8)
			for cd_var: Variant in (meta.get("clips", {}) as Dictionary).values():
				var cd: Dictionary = cd_var as Dictionary
				for i: int in int(cd.get("frames", 1)):
					_same(sheet.get_region(Rect2i(i * cell.x, int(cd.get("row", 0)) * cell.y, cell.x, cell.y)), "%s drawing %d" % [jf, i])
					n += 1
		assert_int(n).override_failure_message(jf + ": no drawings compared").is_greater(10)


## The story people (Seren, Corvin: NpcArt) never use the builders: their flash and aura layers ARE their drawings (one shared array), so the byte builders cannot change them.
func test_the_story_people_do_not_use_the_builders() -> void:
	var a: EnemyArt = NpcArt.get_for(&"seren")
	assert_object(a).is_not_null()
	for cd_var: Variant in a.clips.values():
		var cd: Dictionary = cd_var as Dictionary
		assert_bool(cd["flash"] == cd["frames"] and cd["aura"] == cd["frames"]).is_true()

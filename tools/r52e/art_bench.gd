extends SceneTree
## Run 52 lane E: EnemyArt._flash_of / _aura_of (the shipped per-pixel loops) against the byte versions (_r52_flash_of / _r52_aura_of): every drawing of every sheet under assets/enemies and
## assets/enemies_r52 (and assets/npc: the story people share the sheet format; NpcArt itself never calls the builders) must give the same bytes AND the same format, for four aura colours (white, the
## family tan, a fractional colour, a dark one); prints the time of each.  python tools/godot_slot.py --timeout 300 -- --headless --path . -s res://tools/r52e/art_bench.gd

func _initialize() -> void:
	var files: Array[String] = []
	_scan("res://assets/enemies", files)
	_scan("res://assets/enemies_r52", files)
	_scan("res://assets/npc", files)
	var sheets_seen: Dictionary = {}
	var t_old: int = 0
	var t_new: int = 0
	var n: int = 0
	var bad: int = 0
	var auras: Array[Color] = [Color.WHITE, Color("c8a45a"), Color(0.37, 0.5, 0.61), Color("0b0912")]
	for jf: String in files:
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(jf))
		if not (m is Dictionary):
			continue
		var d: Dictionary = m as Dictionary
		var sheets: Array = [[jf.get_basename() + ".png", d]]
		for ev: Variant in (d.get("extra", []) as Array):
			sheets.append([jf.get_base_dir() + "/" + String((ev as Dictionary).get("png", "")), ev])
		for sh: Array in sheets:
			var png: String = sh[0] as String
			if not ResourceLoader.exists(png) or sheets_seen.has(png):
				continue
			sheets_seen[png] = true
			var meta: Dictionary = sh[1] as Dictionary
			var cl: Array = meta.get("cell", [64, 64]) as Array
			var cell: Vector2i = Vector2i(int(cl[0]), int(cl[1]))
			var sheet: Image = (load(png) as Texture2D).get_image()
			if sheet.is_compressed():
				sheet.decompress()
			sheet.convert(Image.FORMAT_RGBA8)
			for cd_var: Variant in (meta.get("clips", {}) as Dictionary).values():
				var cd: Dictionary = cd_var as Dictionary
				for i: int in int(cd.get("frames", 1)):
					var img: Image = sheet.get_region(Rect2i(i * cell.x, int(cd.get("row", 0)) * cell.y, cell.x, cell.y))
					var aura: Color = auras[n % auras.size()]
					var t0: int = Time.get_ticks_usec()
					var f0: Image = EnemyArt._flash_of(img)
					var a0: Image = EnemyArt._aura_of(img, aura)
					var t1: int = Time.get_ticks_usec()
					var f1: Image = EnemyArt._r52_flash_of(img)
					var a1: Image = EnemyArt._r52_aura_of(img, aura)
					var t2: int = Time.get_ticks_usec()
					t_old += t1 - t0
					t_new += t2 - t1
					n += 1
					if f0.get_data() != f1.get_data() or a0.get_data() != a1.get_data() or f0.get_format() != f1.get_format() or a0.get_format() != a1.get_format() or f0.get_size() != f1.get_size() or a0.get_size() != a1.get_size():
						bad += 1
						print("ART_BENCH DIFF ", png, " clip ", cd.get("row", 0), " drawing ", i)
	print("ART_BENCH sheets %d" % sheets_seen.size())
	print("ART_BENCH drawings %d  differing %d  old %.1f ms  new %.1f ms  (%.2fx)" % [n, bad, float(t_old) / 1000.0, float(t_new) / 1000.0, float(t_old) / maxf(1.0, float(t_new))])
	quit(1 if bad > 0 else 0)


func _scan(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir + "/" + f)
	for sub: String in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + sub, out)

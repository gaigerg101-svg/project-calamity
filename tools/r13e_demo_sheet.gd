extends Node
## Run 13 E: a contact sheet of every Grimoire before/after loop (game/ui/grimoire/upgrade_demo.gd): one loop per row, 8 moments across (4 BEFORE, 4 AFTER), 4 loops a page. Windowed:
##   python tools/godot_slot.py --timeout 200 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r13e_demo_sheet.tscn
## Writes proofs/r13/e/demo_sheet_<n>.png at 2x. Touches no save file: it builds no room and no hero.

const OUT: String = "res://proofs/r13/e/"
const SAMPLES: Array[int] = [12, 24, 36, 50, 82, 94, 106, 124]


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GrimoireHelp.PATH))
	var data: Dictionary = parsed as Dictionary
	var specs: Array[Dictionary] = []
	var names: Array[String] = []
	for table: String in ["nodes", "generic"]:
		var t: Dictionary = data[table] as Dictionary
		for k: Variant in t.keys():
			var d: Dictionary = (t[k] as Dictionary).get("demo", {}) as Dictionary
			if d.is_empty() or str(d.get("k", "")) == "stat" and specs.any(func(s: Dictionary) -> bool: return str(s.get("k", "")) == "stat") or specs.has(d):
				continue
			specs.append(d)
			names.append(str(k))
	var bg: ColorRect = ColorRect.new()
	bg.color = Color("0b0912")
	bg.size = Vector2(640, 360)
	add_child(bg)
	var page: int = 0
	var i: int = 0
	while i < specs.size():
		var made: Array[Control] = []
		for r: int in 4:
			if i + r >= specs.size():
				break
			for c: int in SAMPLES.size():
				var u: UpgradeDemo = UpgradeDemo.new()
				u.position = Vector2(c * 80, r * 90 + 12)
				u.size = Vector2(79, 76)
				u.set_process(false)
				add_child(u)
				u.play(specs[i + r])
				u.set("_t", SAMPLES[c])
				u.queue_redraw()
				made.append(u)
			var l: Label = Label.new()
			l.text = names[i + r]
			l.position = Vector2(2, r * 90 - 3)
			l.add_theme_font_size_override(&"font_size", 8)
			add_child(l)
			made.append(l)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
		img.save_png(ProjectSettings.globalize_path(OUT + "demo_sheet_%d.png" % page))
		print("[r13e-sheet] page %d: %s" % [page, ", ".join(names.slice(i, i + 4))])
		for m: Control in made:
			m.queue_free()
		page += 1
		i += 4
	get_tree().quit(0)

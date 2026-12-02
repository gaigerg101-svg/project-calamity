extends Node
## Run 16 lane D (Step 0): stills of the Grimoire's gear half after BOOTS got its own row. Windowed (a paused menu stops capture.py's tape):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r16d/grimoire_still.tscn
## Writes proofs/r16/d/step0/grimoire_<name>.png at 2x. Never saves GG's files (godot_slot gives the run its own user://; persist is off too).

const OUT: String = "res://proofs/r16/d/step0/"


func _ready() -> void:
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	GrimoireHelp.persist = false
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	SkillNodes.persist = false
	var hero: Hero = room.get_node(^"Hero") as Hero
	var screen: SkillTreeScreen = null
	for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		screen = c2 as SkillTreeScreen
	if screen == null:
		screen = SkillTreeScreen.attach(hero)
	Loadout.test_mode = false
	Loadout.ichor = 30
	Inventory.buy(&"seraph_wings")
	Inventory.buy(&"gale_boots")
	Inventory.buy(&"anchor_greaves")
	Inventory.equip(&"anchor_greaves")
	screen.open()
	await _frames(8)
	screen.set_page(&"ferrum")
	await _frames(6)
	await _save("rows")
	for id: StringName in [&"gitem:gale_boots", &"gitem:anchor_greaves", &"gitem:veilwalkers", &"gitem:skystep_anklet", &"gslot:boots"]:
		screen.select(id)
		await _frames(24)
		await _save("hover_%s" % String(id).get_slice(":", 1))
	screen.close()
	await _frames(4)
	screen.open()
	await _frames(8)
	screen.select(&"gitem:veilwalkers")
	await _frames(12)
	await _save("old_grid")
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _to_srgb(src: Image) -> Image:
	var out: Image = Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			out.set_pixel(x, y, c)
	return out


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8 and img.get_format() != Image.FORMAT_RGB8:
		img = _to_srgb(img)
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png(ProjectSettings.globalize_path(OUT + "grimoire_" + file + ".png"))
	print("[r16d-still] saved %s" % file)

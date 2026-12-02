extends Node
## Run 10 lane D: stills of the Grimoire (Tab) and the pause menu without a tape (a paused menu stops capture.py's tape). Windowed:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r10d_grimoire_still.tscn
## Writes proofs/r10/d/grimoire_*.png (+ _3x of the gear half) and pause_*.png.

const OUT: String = "res://proofs/r10/d/"


func _ready() -> void:
	HeroHud.card_seen = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var screen: SkillTreeScreen = null
	for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		screen = c2 as SkillTreeScreen
	if screen == null:
		screen = SkillTreeScreen.attach(hero)
	Loadout.ichor = 9
	Inventory.buy(&"seraph_wings")
	Inventory.buy(&"ember_greaves")
	Inventory.equip(&"ember_greaves")
	Inventory.unequip(&"acc1")
	Inventory.unequip(&"acc2")
	screen.open()
	await _frames(6)
	screen.select(&"gitem:ember_greaves")
	await _frames(3)
	await _save("grimoire_gear", Rect2i(344, 30, 296, 320))
	screen.select(&"gitem:ichor_touched")
	await _frames(3)
	await _save("grimoire_forsale", Rect2i(344, 30, 296, 320))
	screen.select(&"gslot:acc1")
	await _frames(3)
	await _save("grimoire_empty_slot", Rect2i(344, 30, 296, 320))
	screen.close()
	await _frames(4)
	# damage numbers over a dummy: three sizes, stacking
	var dpos: Vector2 = hero.global_position + Vector2(180, -50)
	DamageNumbers.spawn(get_tree(), dpos, 3)
	DamageNumbers.spawn(get_tree(), dpos, 3)
	DamageNumbers.spawn(get_tree(), dpos + Vector2(40, 0), 1)
	DamageNumbers.spawn(get_tree(), dpos + Vector2(80, 0), 9, Color("fff08a"), true)
	await _frames(8)
	await _save("dmg_numbers", Rect2i(int(dpos.x) - 40, int(dpos.y) - 50, 200, 70))
	var menu: PlaytestMenu = null
	for m: Node in get_tree().root.find_children("*", "", true, false):
		if m is PlaytestMenu and (m as PlaytestMenu).pause_menu != null:
			menu = m as PlaytestMenu
	print("[grimoire-still] menu %s" % menu)
	if menu != null:
		menu.set_pause_open(true)
		await _frames(4)
		var pm: PauseMenu = menu.pause_menu
		print("[grimoire-still] pause open %s vis %s rect %s menu vis %s paused %s" % [pm.is_open, pm.is_visible_in_tree(), pm.get_global_rect(), menu.is_visible_in_tree(), get_tree().paused])
		await _save("pause_main", Rect2i(160, 40, 320, 280))
		menu.pause_menu.move_row(1)  # SETTINGS
		menu.pause_menu.activate()
		await _frames(4)
		await _save("pause_settings", Rect2i(60, 30, 520, 300))
		menu.set_pause_open(false)
		await _frames(2)
		menu.set_open(true)
		await _frames(4)
		await _save("f2_menu", Rect2i(0, 0, 640, 360))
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


func _save(file: String, crop: Rect2i) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _to_srgb(get_viewport().get_texture().get_image())
	img.save_png(ProjectSettings.globalize_path(OUT + file + ".png"))
	var part: Image = img.get_region(crop)
	part.resize(crop.size.x * 3, crop.size.y * 3, Image.INTERPOLATE_NEAREST)
	part.save_png(ProjectSettings.globalize_path(OUT + file + "_3x.png"))
	print("[grimoire-still] saved %s" % file)

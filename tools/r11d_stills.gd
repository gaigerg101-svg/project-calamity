extends Node
## Run 11 lane D: stills of every new screen (no tape: a paused menu stops capture.py's tape). Windowed:
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r11d_stills.tscn
## Writes proofs/r11d/<name>.png (1x, the whole screen) and <name>_3x.png (a crop at 3x, nearest).

const OUT: String = "res://proofs/r11d/"


func _ready() -> void:
	HeroHud.card_seen = true
	F2Tunables.persist = false
	Loadout.persist = false  # never write GG's user://loadout.cfg from a still run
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
	# 1. the Grimoire, bow page, test mode: the UNLOCK ALL button bottom right; QUICK DRAW and FLETCHING on the page
	SkillNodes.reset_for_test()
	Loadout.set_value("test_mode", true)
	screen.open()
	screen.set_page(&"sagitta")
	await _frames(4)
	screen.select(&"sn:bow_quick_draw")
	screen.hover_unlock = true
	await _frames(3)
	await _save("grimoire_bow_test_mode", Rect2i(0, 200, 640, 160))
	screen.hover_unlock = false
	screen.select(&"sn:bow_laser")
	await _frames(3)
	await _save("grimoire_numbers_laser", Rect2i(384, 230, 244, 112))
	screen.set_page(&"ferrum")
	screen.select(&"sn:sword_spin")
	await _frames(3)
	await _save("grimoire_numbers_spin", Rect2i(384, 230, 244, 112))
	screen.set_page(&"sagitta")
	screen.unlock_all()
	await _frames(3)
	await _save("grimoire_after_unlock_all", Rect2i(340, 290, 300, 70))
	screen.set_page(&"ferrum")
	await _frames(3)
	await _save("grimoire_sword_after_unlock_all", Rect2i(0, 30, 344, 320))
	screen.close()
	SkillNodes.reset_for_test()
	Loadout.set_value("test_mode", false)
	await _frames(3)
	var menu: PlaytestMenu = null
	for m: Node in get_tree().root.find_children("*", "", true, false):
		if m is PlaytestMenu and (m as PlaytestMenu).pause_menu != null:
			menu = m as PlaytestMenu
	if menu != null:
		var pm: PauseMenu = menu.pause_menu
		menu.set_pause_open(true)
		await _frames(3)
		pm._go(&"settings")
		pm.row_index = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"]).find(&"auto_charge_fire")
		pm.queue_redraw()
		await _frames(3)
		await _save("pause_settings", Rect2i(100, 40, 440, 280))
		pm._go(&"controls")
		pm.row_index = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"]).find(&"attack_b")
		pm._follow()
		pm.queue_redraw()
		await _frames(3)
		await _save("pause_controls", Rect2i(100, 40, 440, 280))
		pm.waiting_bind = &"grapple"
		pm.row_index = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"]).find(&"grapple")
		pm._follow()
		pm._refresh()
		await _frames(3)
		await _save("pause_controls_waiting", Rect2i(100, 40, 440, 280))
		pm.waiting_bind = &""
		pm._go(&"cheats")
		pm.row_index = pm.rows().map(func(r: Dictionary) -> StringName: return r["id"]).find(&"free_mode")
		pm.queue_redraw()
		await _frames(3)
		await _save("pause_cheats", Rect2i(100, 40, 440, 280))
		# the prompts follow the last device: a pad button press
		var b: InputEventJoypadButton = InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_A
		b.pressed = true
		InputPrompts.note(b)
		pm._go(&"main")
		pm.queue_redraw()
		await _frames(3)
		await _save("pause_main_pad", Rect2i(160, 40, 320, 280))
		InputPrompts.last = &"key"
		menu.set_pause_open(false)
		await _frames(3)
	# the SHOWCASE start (Esc > CHEATS > SHOWCASE START) without the room reload: the purse, the toast, the weapons open with FREE MODE off
	F2Tunables.set_value(Progression.FREE_ID, false)
	Progression.start_showcase(get_tree(), false)
	await _frames(6)
	print("[r11d-still] showcase: ichor %d, magic %s, bow %s, wings %s" % [Inventory.ichor(), Progression.unlocked(&"magic"), Progression.unlocked(&"bow"), Progression.unlocked(&"wings")])
	await _save("showcase_start_hud", Rect2i(0, 0, 320, 90))
	F2Tunables.set_value(Progression.FREE_ID, true)
	Progression.reset_steps()
	# the key card in pad mode and keyboard mode
	var hud: HeroHud = null
	for h2: Node in get_tree().root.find_children("*", "HeroHud", true, false):
		hud = h2 as HeroHud
	if hud != null:
		hud.card_on = true
		hud.card_f = 0
		await _frames(4)
		await _save("key_card_keyboard", Rect2i(166, 232, 308, 112))
		var b2: InputEventJoypadButton = InputEventJoypadButton.new()
		b2.button_index = JOY_BUTTON_A
		b2.pressed = true
		InputPrompts.note(b2)
		hud.card_f = 0
		await _frames(4)
		await _save("key_card_pad", Rect2i(166, 232, 308, 112))
		InputPrompts.last = &"key"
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
	print("[r11d-still] saved %s" % file)

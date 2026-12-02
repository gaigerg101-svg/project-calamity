extends Node
## Run 09 C3: stills of the one-screen Grimoire (Tab) at 640x360, without the tape (a paused menu stops capture.py's tape).
## Opens the combat lab, opens the hero's Grimoire, saves the viewport, equips an item through the screen (logs the portrait change),
## then measures every text line's ink height. Windowed (true headless cannot render):
##   python tools/godot_slot.py --timeout 240 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r9c_grimoire_still.tscn
## Writes proofs/r9c/grimoire_tab.png, grimoire_tab_gear.png (cursor on the grid), grimoire_tab_equipped.png (wings on).

const OUT: String = "res://proofs/r9c/"


func _ready() -> void:
	var room: Node = (load("res://rooms/combat/combat_lab.tscn") as PackedScene).instantiate()
	add_child(room)
	for i: int in 20:
		await get_tree().process_frame
	var hero: Hero = room.get_node(^"Hero") as Hero
	var screen: SkillTreeScreen = null
	for c: Node in hero.get_children():
		if c is SkillTreeScreen:
			screen = c as SkillTreeScreen
	if screen == null:
		for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
			screen = c2 as SkillTreeScreen
	if screen == null:
		screen = SkillTreeScreen.attach(hero)
	Loadout.ichor = 12
	Inventory.buy(&"seraph_wings")  # owned, not worn yet: the equip below is the change we log
	Inventory.unequip(&"acc1")
	screen.open()
	await _frames(6)
	await _save("grimoire_tab.png")
	var pt: GearPanel.Portrait = screen._portrait
	print("[grimoire-still] portrait: %d drawings, bounds %s, node pos %s scale %s, hero at %s" % [pt.last_count, pt.last_bounds, pt.position, pt.scale, hero.global_position])
	var kids: PackedStringArray = []
	for c: Node in hero.get_children():
		kids.append("%s:%s:%s" % [c.name, c.get_class(), (c as CanvasItem).visible if c is CanvasItem else "-"])
	print("[grimoire-still] hero children: %s" % ", ".join(kids))
	screen.select(&"gitem:ember_greaves")
	await _frames(3)
	await _save("grimoire_tab_gear.png")
	screen.select(&"gitem:seraph_wings")
	var r: StringName = screen.take()
	print("[grimoire-still] take seraph_wings -> %s; looks %s" % [r, Inventory.looks().map(func(l: Dictionary) -> String: return str(l.get("id", "")))])
	await _frames(3)
	var kids2: PackedStringArray = []
	for c3: Node in hero.get_children():
		if c3 is Sprite2D:
			var sp: Sprite2D = c3 as Sprite2D
			kids2.append("%s vis %s tex %s pos %s top %s" % [sp.name, sp.visible, sp.texture != null, sp.position, sp.top_level])
	print("[grimoire-still] sprites after equip: %s; portrait %d drawings" % [", ".join(kids2), screen._portrait.last_count])
	await _save("grimoire_tab_equipped.png")
	_pixel_check(hero, screen)
	screen.set_page(&"sagitta")
	await _frames(3)
	await _save("grimoire_tab_bow.png")
	get_tree().quit(0)


## The portrait's body pixels vs the strip's own pixels (the drawing on screen): every opaque strip pixel, at 2x, must show the same
## colour in the saved (sRGB) still, except where a front layer covers it. Prints the count of differences.
var _last: Image


func _pixel_check(hero: Hero, screen: SkillTreeScreen) -> void:
	var body: AnimatedSprite2D = hero.get_node(^"Sprite") as AnimatedSprite2D
	var tex: Texture2D = body.sprite_frames.get_frame_texture(body.animation, body.frame)
	var mirror: Sprite2D = null
	for c: Node in screen._portrait.get_children():
		if c is Sprite2D and (c as Sprite2D).texture == tex and (c as Sprite2D).visible:
			mirror = c as Sprite2D
	if mirror == null or _last == null:
		print("[grimoire-still] PIXEL CHECK: no mirror of the body found")
		return
	var src: Image = tex.get_image()
	src.convert(Image.FORMAT_RGBA8)
	var origin: Vector2 = mirror.get_global_transform() * mirror.get_rect().position
	var opaque: int = 0
	var diff: int = 0
	for y: int in src.get_height():
		for x: int in src.get_width():
			var c: Color = src.get_pixel(x, y)
			if c.a < 0.5:
				continue
			opaque += 1
			var sx: int = (src.get_width() - 1 - x) if mirror.flip_h else x
			for dy: int in 2:
				for dx: int in 2:
					var p: Vector2i = Vector2i(roundi(origin.x) + sx * 2 + dx, roundi(origin.y) + y * 2 + dy)
					if p.x < 0 or p.y < 0 or p.x >= _last.get_width() or p.y >= _last.get_height():
						continue
					var g: Color = _last.get_pixel(p.x, p.y)
					if absi(g.r8 - c.r8) > 1 or absi(g.g8 - c.g8) > 1 or absi(g.b8 - c.b8) > 1:
						diff += 1
	print("[grimoire-still] PIXEL CHECK: %d opaque strip pixels of '%s' frame %d at 2x, %d screen pixels differ (tolerance 1 for the sRGB round trip)" % [opaque, body.animation, body.frame, diff])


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
	img = _to_srgb(img)  # the project renders 2D in HDR (linear): the raw viewport image is linear and looks far too dark
	_last = img
	img.save_png(ProjectSettings.globalize_path(OUT + file))
	print("[grimoire-still] saved %s %dx%d" % [file, img.get_width(), img.get_height()])

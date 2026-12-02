extends Node
## Run 15 lane C: the opal aura from the real game, 4 sheen strengths x 3 backgrounds x idle / run / dash. Run by tools/r15/capture_c_aura.py:
##   python tools/godot_slot.py --timeout 300 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r15/c_aura.tscn -- --out=<abs dir>
## Writes <out>/aura/<bg>_<s>_<act>_<nn>.png (96x72 crops round the hero) and <bg>_<s>_<act>_pair_{on,off,on2,nohero}.png.
## Never writes GG's files: every persist switch is off before anything else.

const CROP: Vector2i = Vector2i(96, 72)
const BGS: Array[String] = ["pitch", "sunset", "wasteland"]

var out: String = ""
var only_bg: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--bg="):
			only_bg = a.substr(5)
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r15/c")
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	for w: StringName in WeaponTiers.WEAPONS:
		WeaponTiers.forced[w] = 1
	DirAccess.make_dir_recursive_absolute(out.path_join("aura"))
	await _aura()
	get_tree().quit(0)


func _room(path: String) -> Node:
	var room: Node = (load(path) as PackedScene).instantiate()
	add_child(room)
	await _frames(20)
	var hero: Hero = room.get_node(^"Hero") as Hero
	var hud: Node = hero.get_node_or_null(^"HeroHud")
	if hud != null and hud.has_method(&"dismiss_card"):
		hud.call(&"dismiss_card")
	HeroCombat.showcase_only = false
	return room


func _bg_room(bg: String) -> Node:
	if bg == "pitch":
		return await _room("res://rooms/light/pitch_room.tscn")
	MoodRoom.start_mood = Mood.IDS.find(StringName(bg))
	return await _room("res://rooms/light/mood_room.tscn")


func _aura() -> void:
	Aura.register_f2()
	F2Tunables.set_value(Aura.LOOK_ROW, 0.0)
	Loadout.test_mode = true
	Inventory.buy(&"storm_choker")
	Inventory.equip(&"storm_choker")
	for bg: String in BGS:
		if only_bg != "" and bg != only_bg:
			continue
		var room: Node = await _bg_room(bg)
		var hero: Hero = room.get_node(^"Hero") as Hero
		var home: Vector2 = Vector2(110.0 if bg != "pitch" else 150.0, hero.global_position.y)
		for s: int in range(1, 5):
			F2Tunables.set_value(Aura.SHEEN_ROW, float(s))
			hero.global_position = home
			hero.velocity = Vector2.ZERO
			hero.facing = 1
			await _phys(90)
			var nm: String = "%s_%d" % [bg, s]
			await _strip(hero, nm + "_idle", 16, 4)
			await _pair(room, hero, nm + "_idle")
			Input.action_press(&"move_right")
			await _phys(16)
			await _strip(hero, nm + "_run", 12, 2)
			await _pair(room, hero, nm + "_run")
			Input.action_press(&"dash")
			await _phys(2)
			Input.action_release(&"dash")
			await _strip(hero, nm + "_dash", 14, 1)
			Input.action_release(&"move_right")
			await _phys(20)
			var au: Aura = Aura.of(hero)
			if au != null:
				print("[r15c] %s px %d tinted %d above %d wisps %d step %d usec" % [nm, au.opal.drawn_px, au.opal.tinted_px, au.opal.above_px, au.opal.wisps(), au.step_usec])
		room.queue_free()
		await _frames(6)
	Inventory.unequip(&"acc1")
	Inventory.unequip(&"acc2")


func _crop_rect(hero: Hero) -> Rect2i:
	var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
	return Rect2i(clampi(int(sp.x) - CROP.x / 2 - 12 * hero.facing, 0, 640 - CROP.x), clampi(int(sp.y) - CROP.y + 12, 0, 360 - CROP.y), CROP.x, CROP.y)


func _grab(r: Rect2i) -> Image:
	await RenderingServer.frame_post_draw
	var raw: Image = get_viewport().get_texture().get_image()
	var part: Image = raw.get_region(r)
	if part.get_format() == Image.FORMAT_RGBA8 or part.get_format() == Image.FORMAT_RGB8:
		part.convert(Image.FORMAT_RGBA8)
		return part
	var o: Image = Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for y: int in r.size.y:
		for x: int in r.size.x:
			var c: Color = part.get_pixel(x, y).linear_to_srgb()
			c.a = 1.0
			o.set_pixel(x, y, c)
	return o


func _strip(hero: Hero, file: String, n: int, every: int) -> void:
	for i: int in n:
		var img: Image = await _grab(_crop_rect(hero))
		img.save_png(out.path_join("aura/%s_%02d.png" % [file, i]))
		await _phys(every)


func _pair(room: Node, hero: Hero, file: String) -> void:
	room.process_mode = Node.PROCESS_MODE_DISABLED
	var r: Rect2i = _crop_rect(hero)
	var au: Aura = Aura.of(hero)
	await _frames(2)
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_on.png" % file))
	if au != null:
		au.visible = false
	await _frames(2)
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_off.png" % file))
	if au != null:
		au.visible = true
	await _frames(2)
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_on2.png" % file))
	hero.visible = false
	if au != null:
		au.visible = false
	await _frames(2)
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_nohero.png" % file))
	hero.visible = true
	if au != null:
		au.visible = true
	room.process_mode = Node.PROCESS_MODE_INHERIT


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

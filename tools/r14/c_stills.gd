extends Node
## Run 14 lane C: every picture the critic needs, from the real game. Run by tools/r14/capture_c.py (never by hand):
##   python tools/godot_slot.py --timeout 280 -- --path . --resolution 640x360 --windowed --audio-driver Dummy res://tools/r14/c_stills.tscn -- --shot=all --out=<abs dir>
## aura:     <out>/aura/<bg>_<style>_<act>_<nn>.png (96x72 crops round the hero), <bg>_<style>_<act>_pair_{on,off,nohero}.png (the same paused frame)
## grimoire: <out>/grimoire_explainer_<n>.png, grimoire_tooltip.png
## rooms:    <out>/room_<name>.png (640x360)
## Never writes GG's files: every persist switch is off before anything else.

const CROP: Vector2i = Vector2i(96, 72)
const BGS: Array[String] = ["pitch", "sunset", "wasteland"]

var shot: String = "all"
var out: String = ""


func _ready() -> void:
	Loadout.persist = false
	Loadout.save_path = ""
	F2Tunables.persist = false
	SkillNodes.persist = false
	GrimoireHelp.persist = false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
	if out == "":
		out = ProjectSettings.globalize_path("res://proofs/r14/c")
	HeroHud.card_seen = true
	Loadout.reset_to_defaults()
	for w: StringName in WeaponTiers.WEAPONS:
		WeaponTiers.forced[w] = 1
	DirAccess.make_dir_recursive_absolute(out.path_join("aura"))
	if shot == "aura" or shot == "all":
		await _aura()
	if shot == "rooms" or shot == "all":
		await _rooms()
	if shot == "grimoire" or shot == "all":
		await _grimoire()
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


# ---------------------------------------------------------------- the aura: 3 styles x 3 backgrounds x idle / run / dash
func _aura() -> void:
	Aura.register_f2()
	Loadout.test_mode = true
	Inventory.buy(&"veil_hollow")
	Inventory.equip(&"veil_hollow")
	for bg: String in BGS:
		var room: Node = await _bg_room(bg)
		var hero: Hero = room.get_node(^"Hero") as Hero
		var home: Vector2 = Vector2(110.0 if bg != "pitch" else 150.0, hero.global_position.y)
		for style: int in 3:
			F2Tunables.set_value(Aura.STYLE_ROW, float(style))
			hero.global_position = home
			hero.velocity = Vector2.ZERO
			hero.facing = 1
			await _phys(100)
			var nm: String = "%s_%d" % [bg, style]
			var au0: Aura = Aura.of(hero)
			if au0 != null:
				print("[r14c] %s idle touch %.2f px %d" % [nm, au0.specter.touch_share, au0.specter.drawn_px])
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
				print("[r14c] %s puffs %d tongues %d motes %d px %d touch %.2f step %d usec" % [nm, au.specter.puffs(), au.specter.tongues(), au.specter.motes(), au.specter.drawn_px, au.specter.touch_share, au.step_usec])
		room.queue_free()
		await _frames(6)
	F2Tunables.set_value(Aura.STYLE_ROW, 0.0)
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


## The same paused frame three times: with the aura, without it, without him. tools/r14/capture_c.py measures the aura from them.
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
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_on2.png" % file))  # the same frame again: whatever differs from the first is not the aura
	hero.visible = false
	if au != null:
		au.visible = false
	await _frames(2)
	(await _grab(r)).save_png(out.path_join("aura/%s_pair_nohero.png" % file))
	hero.visible = true
	if au != null:
		au.visible = true
	room.process_mode = Node.PROCESS_MODE_INHERIT


# ---------------------------------------------------------------- rooms: the Pitch room, the glow room, the rain room, the three moods
func _rooms() -> void:
	var rooms: Array = [["pitch", "res://rooms/light/pitch_room.tscn", -1, 300.0], ["glow", "res://rooms/light/bright_room.tscn", -1, 300.0], ["rain", "res://rooms/light/rain_room.tscn", -1, 300.0]]
	for m: int in Mood.IDS.size():
		rooms.append(["mood_" + String(Mood.IDS[m]), "res://rooms/light/mood_room.tscn", m, 220.0])
	for row: Array in rooms:
		MoodRoom.start_mood = int(row[2])
		var room: Node = await _room(String(row[1]))
		var hero: Hero = room.get_node(^"Hero") as Hero
		hero.global_position = Vector2(float(row[3]), hero.global_position.y)
		await _phys(100)
		var sp: Vector2 = get_viewport().get_canvas_transform() * hero.global_position
		print("[r14c] room %s hero screen %s" % [row[0], sp.round()])
		(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("room_%s.png" % row[0]))
		room.process_mode = Node.PROCESS_MODE_DISABLED
		hero.visible = false
		await _frames(3)
		(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("room_%s_nohero.png" % row[0]))
		room.queue_free()
		await _frames(6)
	MoodRoom.start_mood = -1


# ---------------------------------------------------------------- the Grimoire: the explainer's panels and one tooltip
func _grimoire() -> void:
	var room: Node = await _room("res://rooms/combat/combat_lab.tscn")
	var hero: Hero = room.get_node(^"Hero") as Hero
	var screen: SkillTreeScreen = null
	for c2: Node in get_tree().root.find_children("*", "SkillTreeScreen", true, false):
		screen = c2 as SkillTreeScreen
	if screen == null:
		screen = SkillTreeScreen.attach(hero)
	Loadout.test_mode = false
	Loadout.ichor = 14
	screen.open()
	await _frames(8)
	(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("grimoire_plain.png"))
	if screen.has_method(&"open_explainer"):
		screen.call(&"open_explainer")
		for i: int in 4:
			await _frames(6)
			(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("grimoire_explainer_%d.png" % (i + 1)))
			screen.call(&"explainer_next")
		screen.call(&"close_explainer")
		await _frames(4)
		screen.set_page(&"ferrum")
		screen.select(&"sn:sword_cleave_wave")
		screen.call(&"show_tip", &"sn:sword_cleave_wave")
		await _frames(8)
		(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("grimoire_tooltip.png"))
		screen.set_page(&"sagitta")
		screen.select(&"sn:bow_ricochet")
		screen.call(&"show_tip", &"sn:bow_ricochet")
		await _frames(8)
		(await _grab(Rect2i(0, 0, 640, 360))).save_png(out.path_join("grimoire_tooltip_2.png"))
	screen.close()
	room.queue_free()
	await _frames(4)


func _phys(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

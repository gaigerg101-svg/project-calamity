extends Node
## Run 39 lane U (item 2; successor of tools/r38u/u_clip.gd): records the REPLAY clips whose recipes are in data/tree_clips_r39.json (not 'frozen') on tools/r39u/ledge_stage.tscn, a one-screen lab copy with ONE ledge and
## ONE grapple ring (the camera never scrolls, so a fixed window shows the same wall in every frame). It loads the stage, owns the node(s) for the take (R38Nodes.forced), performs the recipe through the same
## Input.action_press path as the keyboard (or sets an aim point / spawns Ichor / buys a node), and saves a native-pixel window every 5 ticks (12 fps) to <out>/<id>/f###.png. A window is a canvas of parts:
## a fixed screen rect ("src") or one that follows the hero ("follow": [w, h, ox, oy] from his chest), so a HUD clip is the HUD's own pixels above the hero's. Never scaled (zero-mixel rule 2).
##   python tools/godot_slot.py --timeout 280 -- --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/r39u/u_clip.tscn -- --out=<abs dir> [--only=ledge,pull] [--full=1] [--log=1]
## tools/r39u/u_clip_pack.py packs the frames into assets/ui/r38/clips/<id>.png (a strip) and merges data/tree_clips_r38.json (the file R38Nodes reads).
const RECIPES: String = "res://data/tree_clips_r39.json"
const STAGES: Dictionary = {"ledge": "res://tools/r39u/ledge_stage.tscn"}
const EVERY: int = 5
const LEN: int = 90  ## ticks recorded per clip: 18 frames = 1.5 s at 12 fps

var out_dir: String = ""
var only: Array[String] = []
var full: bool = false  ## also dump the whole 640 x 360 frame (geometry checks)
var log_ticks: bool = false
var room: Node = null
var hero: Hero = null
var notes: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Story.headless_on = true
	Story.name_path = "user://tests/u_clip39.cfg"
	Chain.chain_path = "user://tests/u_clip39_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only.assign(a.trim_prefix("--only=").split(","))
		elif a == "--full=1":
			full = true
		elif a == "--log=1":
			log_ticks = true
	await get_tree().process_frame
	Story.register_f2()
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RECIPES)) as Dictionary
	var clips: Dictionary = js["clips"] as Dictionary
	for id: String in clips:
		var rc: Dictionary = clips[id] as Dictionary
		if bool(rc.get("frozen", false)) or (not only.is_empty() and not only.has(id)):
			continue
		await _record(id, rc)
	var f: FileAccess = FileAccess.open(out_dir + "/notes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("U_CLIP_DONE\n", "\n".join(notes))
	get_tree().quit()


class _Backdrop extends Control:
	func _draw() -> void:  # the same dusk-violet hard bands and pillars as the Run 38 clips (master + yard palette, no gradient)
		var bands: Array[Color] = [Color("443060"), Color("4f3866"), Color("5b3d6e"), Color("684472"), Color("774a78")]
		for i: int in bands.size():
			draw_rect(Rect2(0, float(i) * 72.0, 640, 72), bands[i])
		var x: float = 24.0
		while x < 640.0:
			draw_rect(Rect2(x, 0, 14, 360), Color("4a3a6c"))
			draw_rect(Rect2(x, 0, 2, 360), Color("5b3d6e"))
			x += 96.0


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load_stage(stage: String) -> void:
	if room != null and is_instance_valid(room):
		room.free()
		await get_tree().process_frame
	room = (load(STAGES[stage] as String) as PackedScene).instantiate()
	add_child(room)
	var pic: Control = _Backdrop.new()
	pic.size = Vector2(640, 360)
	pic.z_index = -4000
	pic.z_as_relative = false
	room.add_child(pic)
	await wait(24)
	hero = room.get_node_or_null(^"Hero") as Hero
	for cl: Node in room.find_children("*", "CanvasLayer", true, false):  # re-hide after the hero built his HUD: only the HeroHud stays
		if cl is HeroHud or cl.get_parent() == hero:
			continue
		(cl as CanvasLayer).visible = false


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.linear_to_srgb()  # the 2D buffer is linear: without this every clip reads black (Run 35 U)
	return img


func _compose(img: Image, rc: Dictionary) -> Image:
	var cv: Array = rc["canvas"] as Array
	var out: Image = Image.create(int(cv[0]), int(cv[1]), false, Image.FORMAT_RGBA8)
	var chest: Vector2 = hero.get_global_transform_with_canvas().origin + Vector2(0.0, -26.0)
	for p: Variant in (rc["parts"] as Array):
		var part: Dictionary = p as Dictionary
		var dst: Array = part["dst"] as Array
		var r: Rect2i
		if part.has("src"):
			var s: Array = part["src"] as Array
			r = Rect2i(int(s[0]), int(s[1]), int(s[2]), int(s[3]))
		else:
			var f: Array = part["follow"] as Array
			var w: int = int(f[0])
			var h: int = int(f[1])
			var c: Vector2 = chest + Vector2(float(f[2]) * float(hero.facing), float(f[3]))
			if part.has("fixed_x"):  # the window keeps this x (the same wall in every frame) and follows him up and down
				c.x = float(part["fixed_x"])
			var top: int = clampi(roundi(c.y) - h / 2, 0, img.get_height() - h)
			if part.has("ymin"):  # the window's top stays inside [ymin, ymax]: the ledge stays in view while he rises and falls
				top = clampi(top, int(part["ymin"]), int(part["ymax"]))
			r = Rect2i(clampi(roundi(c.x) - w / 2, 0, img.get_width() - w), top, w, h)
		out.blit_rect(img, r, Vector2i(int(dst[0]), int(dst[1])))
	return out


func _record(id: String, rc: Dictionary) -> void:
	await _load_stage(String(rc["stage"]))
	if hero == null:
		notes.append("%s: no hero" % id)
		return
	Loadout.test_mode = true
	Kit.force_active = 0
	R38Nodes.forced.clear()
	for nid: Variant in (rc.get("nodes", []) as Array):
		R38Nodes.forced[StringName(String(nid))] = true
	Inventory.emit_signal(&"gear_changed")  # the hero re-reads max_hp / mana (HEART, WELL)
	var w: StringName = StringName(String(rc["w"]))
	Loadout.set_value("weapon", w)
	if hero.combat != null:
		hero.combat.select_weapon(w)
	TreePages.set_tier(w, int(rc["tier"]))
	var st: Array = rc.get("start", [300, 320]) as Array
	hero.global_position = Vector2(float(st[0]), float(st[1]))
	hero.velocity = Vector2.ZERO
	await wait(int(rc.get("settle", 30)))
	if rc.has("mana"):
		hero.combat.mana = float(rc["mana"])
	if rc.has("aim"):
		var am: Array = rc["aim"] as Array
		hero.grapple.aim_point = Vector2(float(am[0]), float(am[1]))
	var dir: String = "%s/%s" % [out_dir, id]
	DirAccess.make_dir_recursive_absolute(dir)
	var releases: Dictionary = {}
	var acts: Array = rc["acts"] as Array
	var n: int = 0
	var left: int = -1  ## the tick he left the ground for the first time (a "leave" act counts from it)
	var held: int = -1  ## the tick the rope first held him (a "hang" act counts from it)
	var was_floor: bool = hero.is_on_floor()
	var max_hp0: int = hero.max_hp
	var log: Array[String] = []
	for t: int in LEN:
		for a: Variant in acts:
			var ad: Dictionary = a as Dictionary
			if (ad.has("t") and int(ad["t"]) == t) or (ad.has("leave") and left >= 0 and t == left + int(ad["leave"])) or (ad.has("hang") and held >= 0 and t == held + int(ad["hang"])):
				if ad.has("do"):
					Input.action_press(StringName(String(ad["do"])))
					var rt: int = t + int(ad["hold"])
					releases[rt] = (releases.get(rt, []) as Array) + [StringName(String(ad["do"]))]
				elif ad.has("buy"):
					R38Nodes.forced[StringName(String(ad["buy"]))] = true
					Inventory.emit_signal(&"gear_changed")
				elif ad.has("ichor"):
					var ip: Array = ad["ichor"] as Array
					IchorDrop.spawn(get_tree(), Vector2(float(ip[0]), float(ip[1])), 1)
		if releases.has(t):
			for act: Variant in releases[t] as Array:
				Input.action_release(act as StringName)
		await get_tree().physics_frame
		for h: Node in hero.get_children():  # the first-room KEYS card is not part of any clip
			if h is HeroHud:
				(h as HeroHud).dismiss_card()
				(h as HeroHud).room_f = 0
		if was_floor and left < 0 and not hero.is_on_floor():
			left = t
		if held < 0 and hero.grapple_phase == &"hold":
			held = t
		if log_ticks:
			log.append("t%d pos=(%.0f,%.0f) v=(%.0f,%.0f) st=%s gr=%s mana=%.1f hp=%d/%d" % [t, hero.global_position.x, hero.global_position.y, hero.velocity.x, hero.velocity.y, String(hero.state), String(hero.grapple_phase), hero.combat.mana, hero.hp, hero.max_hp])
		if t % EVERY == 0:
			var img: Image = await _grab()
			if full:
				img.save_png("%s/full%03d.png" % [dir, n])
			_compose(img, rc).save_png("%s/f%03d.png" % [dir, n])
			n += 1
	for act2: StringName in InputSampler.ACTIONS:
		Input.action_release(act2)
	notes.append("%s: %d frames, state=%s, rope held at tick %d, left the ground at tick %d, max_hp %d -> %d, mana now %.1f" % [id, n, String(hero.state), held, left, max_hp0, hero.max_hp, hero.combat.mana])
	if log_ticks:
		notes.append("\n".join(log))
	R38Nodes.forced.clear()
	await wait(10)

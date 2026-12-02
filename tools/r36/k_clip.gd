extends Node
## Run 36 lane K, item 3 (rules K6, K8): the lab clip recorder. For every node of the skill tree it loads the combat lab, sets the weapon / tier / path, performs a short scripted
## use of the power through the same Input.action_press path as the keyboard, and saves a native-pixel 96 x 96 crop around the hero every 5 ticks (12 fps) to <out>/<id>/f###.png.
## tools/r36/k_clip_pack.py then packs them into assets/ui/r36/clips/<id>.png (a strip) + data/tree_clips.json. Windowed through godot_slot (its own user://):
##   python tools/godot_slot.py --timeout 280 -- --path . --windowed --resolution 1280x720 --audio-driver Dummy res://tools/r36/k_clip.tscn -- --out=<abs dir> [--only=ferrum_t1,dash]
const LAB: String = "res://rooms/combat/combat_lab.tscn"
const CROP: int = 80  ## the hero (48 px) fills 60 % of the clip
const EVERY: int = 5
const LEN: int = 90  ## ticks recorded per clip: 18 frames = 1.5 s at 12 fps
const WEAPONS: Array[StringName] = [&"ferrum", &"arcanum", &"sagitta"]
const IDS: Array[StringName] = [&"t1", &"t2", &"t3", &"a4", &"a8", &"b4", &"b8"]
const TIER: Dictionary[StringName, int] = {&"t1": 1, &"t2": 2, &"t3": 3, &"a4": 4, &"a8": 8, &"b4": 4, &"b8": 8}
const PATH: Dictionary[StringName, StringName] = {&"a4": &"a", &"a8": &"a", &"b4": &"b", &"b8": &"b"}

var out_dir: String = ""
var only: Array[String] = []
var room: Node = null
var hero: Hero = null
var notes: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	F2Tunables.persist = false
	Loadout.persist = false
	Loadout.save_path = ""
	Story.headless_on = true
	Story.name_path = "user://tests/k_clip.cfg"
	Chain.chain_path = "user://tests/k_clip_chain.cfg"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			only.assign(a.trim_prefix("--only=").split(","))
	await get_tree().process_frame
	Story.register_f2()
	for id: String in _recipes():
		if not only.is_empty() and not only.has(id):
			continue
		await _record(id, (_recipes()[id] as Dictionary))
	var f: FileAccess = FileAccess.open(out_dir + "/notes.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	print("K_CLIP_DONE\n", "\n".join(notes))
	get_tree().quit()


## id -> {w, tier, path, acts: [[tick, action, hold_ticks], ...], kit: bool (every key), wings: bool}
func _recipes() -> Dictionary:
	var r: Dictionary = {}
	for w: StringName in WEAPONS:
		for id: StringName in IDS:
			var acts: Array = [[4, &"attack_a", 80]] if w == &"ferrum" else [[4, &"attack_a", 2], [32, &"attack_a", 2], [58, &"attack_a", 2]]
			r["%s_%s" % [w, id]] = {"w": w, "tier": TIER[id], "path": PATH.get(id, &""), "acts": acts}
	r["jump"] = {"w": &"ferrum", "tier": 1, "acts": [[6, &"jump", 22]]}
	r["double_jump"] = {"w": &"ferrum", "tier": 1, "acts": [[6, &"jump", 14], [30, &"jump", 12]]}
	r["dash"] = {"w": &"ferrum", "tier": 1, "acts": [[4, &"move_right", 80], [14, &"dash", 1]]}
	r["dash2"] = {"w": &"ferrum", "tier": 1, "acts": [[4, &"move_right", 80], [10, &"dash", 1], [40, &"dash", 1]]}
	r["float"] = {"w": &"ferrum", "tier": 1, "acts": [[4, &"jump", 12], [26, &"jump", 60]]}
	r["grapple"] = {"w": &"ferrum", "tier": 1, "x": 1490.0, "settle": 110, "acts": [[8, &"grapple", 40]]}
	r["gear_coat"] = {"w": &"ferrum", "tier": 1, "equip": &"academy_robes", "acts": [[4, &"move_right", 70]]}
	r["gear_gale"] = {"w": &"ferrum", "tier": 1, "equip": &"gale_boots", "acts": [[4, &"jump", 12], [20, &"dash", 1], [44, &"dash", 1]]}
	r["gear_ember"] = {"w": &"ferrum", "tier": 1, "equip": &"ember_greaves", "acts": [[4, &"move_right", 86]]}
	r["gear_anchor"] = {"w": &"ferrum", "tier": 1, "equip": &"anchor_greaves", "acts": [[4, &"jump", 16], [30, &"move_down", 40], [32, &"dash", 1]]}
	r["gear_veil"] = {"w": &"ferrum", "tier": 1, "equip": &"veilwalkers", "acts": [[4, &"move_right", 86], [40, &"jump", 10]]}
	r["gear_wings"] = {"w": &"ferrum", "tier": 1, "equip": &"seraph_wings", "acts": [[6, &"jump", 80]]}
	r["gear_lantern"] = {"w": &"ferrum", "tier": 1, "equip": &"grave_lantern", "acts": [[4, &"jump", 20], [60, &"move_down", 6]]}
	r["wings"] = {"w": &"ferrum", "tier": 1, "wings": true, "acts": [[6, &"jump", 80]]}
	return r


class _Backdrop extends Control:
	func _draw() -> void:  # master + yard palette, hard bands (no gradient): dusk violet over rose, a few pillars
		var bands: Array[Color] = [Color("443060"), Color("4f3866"), Color("5b3d6e"), Color("684472"), Color("774a78")]
		for i: int in bands.size():
			draw_rect(Rect2(0, float(i) * 72.0, 1600, 72), bands[i])
		var x: float = 24.0
		while x < 1600.0:
			draw_rect(Rect2(x, 0, 14, 360), Color("4a3a6c"))
			draw_rect(Rect2(x, 0, 2, 360), Color("5b3d6e"))
			x += 96.0


func wait(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _load_lab() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await get_tree().process_frame
	room = (load(LAB) as PackedScene).instantiate()
	add_child(room)
	var pic: Control = _Backdrop.new()  # a mid-tone painted wall behind the lab (its own backdrop is near black): the clip must read in a small window
	pic.size = Vector2(1600, 360)
	pic.z_index = -4000
	pic.z_as_relative = false
	room.add_child(pic)
	for cl: Node in room.find_children("*", "CanvasLayer", true, false):  # no lab legend or HUD words in a clip
		(cl as CanvasLayer).visible = false
	await wait(24)
	hero = room.get_node_or_null(^"Hero") as Hero
	if hero == null:
		hero = get_tree().get_first_node_in_group(&"hero") as Hero


func _record(id: String, rc: Dictionary) -> void:
	await _load_lab()
	if hero == null:
		notes.append("%s: no hero" % id)
		return
	if rc.has("equip"):
		Inventory.reset_to_defaults()
	Loadout.test_mode = true
	Kit.force_active = 0
	var w: StringName = rc["w"] as StringName
	Loadout.set_value("weapon", w)
	if hero.combat != null:
		hero.combat.select_weapon(w)
	TreePages.set_tier(w, int(rc["tier"]))
	var p: StringName = rc.get("path", &"") as StringName
	if p != &"":
		TreePages.pick_path(w, p)
	if bool(rc.get("wings", false)):
		Inventory.buy(&"seraph_wings")
		Inventory.equip(&"seraph_wings")
	if rc.has("equip"):
		Inventory.give(rc["equip"] as StringName)
		Inventory.equip(rc["equip"] as StringName)
	var hx: float = float(rc.get("x", 300.0))
	hero.global_position = Vector2(hx, 318.0)
	hero.velocity = Vector2.ZERO
	var lab: Node = room
	var straw: Node2D = lab.get("straw_a") as Node2D
	if straw != null:
		straw.global_position = Vector2(hx + 54.0, straw.global_position.y) if not rc.has("x") else Vector2(120.0, straw.global_position.y)
	await wait(int(rc.get("settle", 30)))  # the camera catches up to a far start
	var dir: String = "%s/%s" % [out_dir, id]
	DirAccess.make_dir_recursive_absolute(dir)
	var releases: Dictionary = {}
	var acts: Array = rc["acts"] as Array
	var n: int = 0
	for t: int in LEN:
		for a: Variant in acts:
			var arr: Array = a as Array
			if int(arr[0]) == t:
				Input.action_press(arr[1] as StringName)
				releases[int(arr[0]) + int(arr[2])] = (releases.get(int(arr[0]) + int(arr[2]), []) as Array) + [arr[1]]
		if releases.has(t):
			for act: Variant in releases[t] as Array:
				Input.action_release(act as StringName)
		await get_tree().physics_frame
		if t % EVERY == 0:
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.linear_to_srgb()  # the 2D buffer is linear: without this every clip reads black (Run 35 U)
			var c: Vector2 = hero.get_global_transform_with_canvas().origin + Vector2(14.0 * float(hero.facing), -26.0)
			var x: int = clampi(roundi(c.x) - CROP / 2, 0, img.get_width() - CROP)
			var y: int = clampi(roundi(c.y) - CROP / 2, 0, img.get_height() - CROP)
			img.get_region(Rect2i(x, y, CROP, CROP)).save_png("%s/f%03d.png" % [dir, n])
			n += 1
	for act2: StringName in InputSampler.ACTIONS:
		Input.action_release(act2)
	notes.append("%s: %d frames, state=%s" % [id, n, String(hero.state)])
	await wait(10)

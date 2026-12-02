class_name PaperDoll
extends Node
## Run 09 B1: the paper doll (Terraria-style gear on our PixelLab drawings, docs/kickoff/V3_RUN_09.md "The one new method").
## A child of the hero's visual (HeroPLVisual.set_gear makes it). Two ways gear sticks on, and no drawing is ever redone:
##   1. DYES (worn pieces: boots, coat, trousers): every hero strip has a region mask (assets/approved/hero_pl/masks/<strip>.png, written by
##      tools/paperdoll/sockets_masks.py; one palette colour per region, data/anim/hero_pl/sockets/regions.json). A dye remaps the region's colours,
##      sorted dark -> light, onto an art/palette.json ramp, baked once per strip at equip time into an ImageTexture that replaces the strip
##      in the body's AtlasTextures. Alpha stays 0 / 255, only palette colours, nothing is scaled. `glow: {region: "sole"}` paints the
##      lowest fill pixel of every boot column with the ramp's brightest colour (1 px).
##   2. SOCKET LAYERS (things that stick out: wings, lantern, orb): a Sprite2D beside the body whose root pixel is put exactly on the socket
##      pixel of the drawing on screen (sockets per drawing: data/anim/hero_pl/sockets/<clip>_sockets.json, layers_sockets.json), every frame,
##      flipped with facing (flip_h only). Layer art: data/anim/hero_pl/gear/<sprite>.json {png, cell, root, anims}.
## Draw order, back to front: back layers, the body (legs, upper) with its dyes, the weapon and the front layers.
## Weapon looks (sword / bow / hand glow) are drawn by the visual's own weapon code (lane A); the doll skips them.

const SOCK_DIR: String = "res://data/anim/hero_pl/sockets/"
const STRIP_DIR: String = "res://assets/approved/hero_pl/"
const MASK_DIR: String = "res://assets/approved/hero_pl/masks/"
const GEAR_DIR: String = "res://data/anim/hero_pl/gear/"
const REGIONS_JSON: String = "res://data/anim/hero_pl/sockets/regions.json"
const PALETTE_JSON: String = "res://art/palette.json"
## Run 22 A (GG_WANTS B3/F3, the critic: "the boots are dyed the same gold-orange; gold means parry only"): an item's `look.dye_r22` replaces its `look.dye` while F2 BODY > R22 GEAR OFF GOLD is ON
## (Ember Greaves: umbra orange -> soul_ink, a weapon-free blue with a pale sole). Takes effect when the gear is put on. OFF = Run 21.
const OFF_GOLD_ROW: StringName = &"r22a_gear_off_gold"
const WEAPON_SPRITES: Array[String] = ["sword", "bow", "hand_glow"]
const FOOT_SOCKETS: Array[StringName] = [&"foot_l", &"foot_r"]

static var _index: Dictionary = {}  ## strip res path -> {cell: Vector2i, drawings: Array, mask: String}
static var _region_col: Dictionary = {}  ## region -> Color (the mask colour)
static var _ramps: Dictionary = {}  ## ramp name -> Array[Color], dark -> light
static var _bake_cache: Dictionary = {}  ## "<strip>|<dye signature>" -> ImageTexture

var visual: HeroVisual
var _looks: Array = []
var _dyes: Dictionary = {}  ## region -> ramp name
var _glow: Dictionary = {}  ## region -> "sole" | "rim"
var _layers: Array[Dictionary] = []  ## {id, sprite, socket, z, node: Sprite2D, root: Vector2i, cell: Vector2i, gap: float}
var _orig: Dictionary = {}  ## AtlasTexture -> its own strip (put back when the dye comes off)
var _connected: bool = false


static func load_index() -> void:
	if not _index.is_empty():
		return
	for f: String in DirAccess.get_files_at(SOCK_DIR):
		var ext: bool = f.ends_with("_sockets_ext.json")  # Run 16 B: a strip outside the approved folder names itself ("strip") and its mask ("mask_path", optional) by res path
		if not f.ends_with("_sockets.json") and not ext:
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SOCK_DIR + f))
		if not d is Dictionary:
			continue
		var strips: Dictionary = (d as Dictionary).get("strips", {}) as Dictionary
		for k: Variant in strips.keys():
			var s: Dictionary = strips[k] as Dictionary
			var png: String = String(s.get("mask", "")).trim_prefix("masks/")
			var cell: Array = s.get("cell", (d as Dictionary).get("cell_size", [64, 64])) as Array
			if ext:
				_index[String(s.get("strip", ""))] = {"cell": Vector2i(int(cell[0]), int(cell[1])), "drawings": s.get("drawings", []), "mask": String(s.get("mask_path", ""))}
				continue
			_index[STRIP_DIR + png] = {"cell": Vector2i(int(cell[0]), int(cell[1])), "drawings": s.get("drawings", []), "mask": MASK_DIR + png}
	var rj: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGIONS_JSON)) if FileAccess.file_exists(REGIONS_JSON) else null
	if rj is Dictionary:
		var regs: Dictionary = (rj as Dictionary).get("regions", {}) as Dictionary
		for r: Variant in regs.keys():
			_region_col[String(r)] = Color(String(regs[r]))
	var pj: Variant = JSON.parse_string(FileAccess.get_file_as_string(PALETTE_JSON))
	if pj is Dictionary:
		var rp: Dictionary = (pj as Dictionary).get("ramps", {}) as Dictionary
		for n: Variant in rp.keys():
			var cols: Array[Color] = []
			for h: Variant in rp[n] as Array:
				cols.append(Color(String(h)))
			_ramps[String(n)] = cols


## The sockets of drawing `i` of a strip (cell px, facing right), or {}.
static func drawing_sockets(strip_path: String, i: int) -> Dictionary:
	load_index()
	var e: Dictionary = _index.get(index_key(strip_path), {}) as Dictionary
	var dr: Array = e.get("drawings", []) as Array
	if i < 0 or i >= dr.size():
		return {}
	return dr[i] as Dictionary


static func has_strip(strip_path: String) -> bool:
	load_index()
	return _index.has(index_key(strip_path))


## Run 15 C: the fall clips' rim-lit strips (assets/hero_fall_r15/) are recolours of the approved ones with the same pixels in the same places, so they
## share the approved strip's masks and sockets.
static func index_key(strip_path: String) -> String:
	if strip_path.begins_with("res://assets/hero_fall_r15/") and strip_path.get_file() != "fall_tumble.png":  # the tumble is redrawn (new silhouette): its own sockets (fall_tumble_r15_sockets_ext.json), no mask yet
		return STRIP_DIR + strip_path.get_file()
	return strip_path


static func ramp(ramp_name: String) -> Array[Color]:
	load_index()
	var out: Array[Color] = []
	var parts: PackedStringArray = ramp_name.split("@")  # Run 09 B5: "ramp@a-b" = the ramp's colours a..b only (a darker or lighter part of it)
	var full: Array = _ramps.get(parts[0], []) as Array
	if parts.size() < 2 or full.is_empty():
		out.assign(full)
		return out
	var ab: PackedStringArray = parts[1].split("-")
	var lo: int = clampi(int(ab[0]), 0, full.size() - 1)
	var hi: int = clampi(int(ab[ab.size() - 1]), lo, full.size() - 1)
	out.assign(full.slice(lo, hi + 1))
	return out


## The brightest colour of a dye's whole ramp (the 1 px glow uses it, whatever part of the ramp the fill uses).
static func ramp_top(ramp_name: String) -> Color:
	var full: Array[Color] = ramp(ramp_name.split("@")[0])
	return full[full.size() - 1] if not full.is_empty() else Color.WHITE


func attach(v: HeroVisual) -> void:
	visual = v
	process_priority = 1000  # after everything that sets the drawing this frame
	process_physics_priority = 1000
	load_index()
	if not _connected and Engine.get_main_loop() is SceneTree:
		var inv: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Inventory")
		if inv != null and inv.has_signal(&"gear_changed"):
			inv.connect(&"gear_changed", _on_gear_changed)
			_connected = true
		var lo: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Loadout")
		if lo != null and lo.has_signal(&"changed") and not lo.is_connected(&"changed", _on_loadout_changed):
			lo.connect(&"changed", _on_loadout_changed)  # the old 2-slot accessories (old saves, F2, CHEATS) change the look too
	if not Events.hero_jumped.is_connected(_on_jumped):
		Events.hero_jumped.connect(_on_jumped)


func _on_gear_changed() -> void:
	var inv: Node = get_tree().root.get_node_or_null(^"Inventory") if is_inside_tree() else null
	if inv != null and visual != null:
		visual.set_gear(inv.call(&"looks") as Array)


func _on_loadout_changed(key: StringName) -> void:
	if String(key).begins_with("accessory"):
		_on_gear_changed()


## A double jump beats the wings once.
func _on_jumped(_pos: Vector2, kind: StringName) -> void:
	if kind != &"double":
		return
	for L: Dictionary in _layers:
		if L.has("pose"):
			(L["pose"] as WingPose).start_flap(R36Kit.beat_ticks() if String(L.get("variant", "")) in ["r36", "r38"] else WingPose.DJ_BEAT_F)


func _exit_tree() -> void:
	_clear_layers()
	_undye()
	if Events.hero_jumped.is_connected(_on_jumped):
		Events.hero_jumped.disconnect(_on_jumped)


## The looks of accessories worn through the old Loadout slots that Inventory does not list (old saves, F2, CHEATS cycles).
static func _legacy_looks(looks: Array) -> Array:
	var ml: MainLoop = Engine.get_main_loop()
	if not ml is SceneTree:
		return []
	var lo: Node = (ml as SceneTree).root.get_node_or_null(^"Loadout")
	var inv: Node = (ml as SceneTree).root.get_node_or_null(^"Inventory")
	if lo == null or inv == null or not lo.has_method(&"accessories"):
		return []
	var have: Array[String] = []
	for l: Variant in looks:
		have.append(String((l as Dictionary).get("id", "")))
	var out: Array = []
	for id: Variant in lo.call(&"accessories") as Array:
		var s: String = String(id)
		if s == "" or have.has(s):
			continue
		var row: Dictionary = inv.call(&"item", StringName(s)) as Dictionary
		var look: Dictionary = (row.get("look", {}) as Dictionary).duplicate(true)
		if look.is_empty():
			continue
		look["id"] = s
		look["tier"] = 1
		out.append(look)
	return out


## True while the doll draws a layer for this item (AccessoryFx then hides its old pixelfx wings).
func has_layer(id: String) -> bool:
	for L: Dictionary in _layers:
		if String(L["id"]) == id:
			return true
	return false


# ------------------------------------------------------------------ the looks
func set_looks(looks: Array) -> void:
	_looks = looks.duplicate(true)
	_looks.append_array(_legacy_looks(_looks))
	_dyes.clear()
	_glow.clear()
	_clear_layers()
	for l: Variant in _looks:
		var look: Dictionary = l as Dictionary
		var dye: Dictionary = look.get("dye", {}) as Dictionary
		if look.has("dye_r22") and F2Tunables.get_b(OFF_GOLD_ROW, true):
			dye = look["dye_r22"] as Dictionary  # Run 22 A: the weapon-free dye
		for r: Variant in dye.keys():
			_dyes[String(r)] = String(dye[r])
		var gl: Dictionary = look.get("glow", {}) as Dictionary
		for r: Variant in gl.keys():
			_glow[String(r)] = String(gl[r])
		if look.has("layer"):
			_add_layer(String(look.get("id", "")), look["layer"] as Dictionary)
	_apply_dyes()
	update_layers()


func debug() -> Dictionary:
	var ls: Array = []
	for L: Dictionary in _layers:
		ls.append({"id": L["id"], "socket": String(L["socket"]), "gap_px": L["gap"], "z": L["z"], "visible": (L["node"] as Sprite2D).visible,
			"pose": String(L.get("pose_name", "")), "cell": int(L.get("cell_i", 0)), "flaps": (L["pose"] as WingPose).flaps if L.has("pose") else 0, "feathers": int(L.get("feathers", 0)),
			"variant": String(L.get("variant", "")), "so": L.get("so", Vector2.ZERO), "pos": (L["node"] as Sprite2D).position})
	return {"layers": ls, "dyes": _dyes.duplicate(), "glow": _glow.duplicate()}


# ------------------------------------------------------------------ dyes
func _frames_of(s: AnimatedSprite2D) -> Array[AtlasTexture]:
	var out: Array[AtlasTexture] = []
	if s == null or s.sprite_frames == null:
		return out
	for a: StringName in s.sprite_frames.get_animation_names():
		for i: int in s.sprite_frames.get_frame_count(a):
			var at: AtlasTexture = s.sprite_frames.get_frame_texture(a, i) as AtlasTexture
			if at != null:
				out.append(at)
	return out


func _body_sprites() -> Array[AnimatedSprite2D]:
	var out: Array[AnimatedSprite2D] = []
	if visual == null:
		return out
	if visual.sprite != null:
		out.append(visual.sprite)
	var lg: Variant = visual.get(&"legs")
	if lg is AnimatedSprite2D:
		out.append(lg as AnimatedSprite2D)
	return out


func _undye() -> void:
	for at: Variant in _orig.keys():
		if is_instance_valid(at):
			(at as AtlasTexture).atlas = _orig[at] as Texture2D
	_orig.clear()


func _apply_dyes() -> void:
	_undye()
	if _dyes.is_empty():
		return
	var sig: String = dye_sig(_dyes, _glow)
	for s: AnimatedSprite2D in _body_sprites():
		for at: AtlasTexture in _frames_of(s):
			var src: Texture2D = at.atlas
			if src == null or not has_strip(src.resource_path):
				continue
			var baked: Texture2D = _bake(src, sig)
			if baked != null:
				_orig[at] = src
				at.atlas = baked


func _bake(src: Texture2D, sig: String) -> Texture2D:
	return _bake_with(src, sig, _dyes, _glow)


## The signature _apply_dyes bakes under (the dyes, the glow, F2 R21 GEAR ALIVE).
static func dye_sig(dyes: Dictionary, glow: Dictionary) -> String:
	return JSON.stringify([dyes, glow, F2Tunables.get_b(WingPose.ALIVE_ROW, true)])


## Run 28 F (CONTINUE straight into the Chapel: its reward dyed 208 strips in one 2.5 s frame): the cache is shared with a worker thread
## (prebake_async), so every read and write of it holds this lock.
static var _bake_mx: Mutex = Mutex.new()
static var _async_tasks: Array[int] = []


# R63K begin
## Run 63 K (S's finding in W's no-god Wasteland walk: 125 x "Cannot call method 'lock' on a null value" in prebake_step: the static's object
## initializer read null mid-run, intermittently): every lock goes through this getter, which makes the mutex when it is missing.
static func _mx() -> Mutex:
	if _bake_mx == null:
		_bake_mx = Mutex.new()
	return _bake_mx
# R63K end


## The same bakes as prebake_step for a whole dye set, on a worker thread (the CONTINUE path, which has no story to bake under). The strips
## land in the same cache under the same keys; an equip before it is done bakes what is missing itself, as before. None headless (tests).
static func prebake_async(dyes: Dictionary, glow: Dictionary) -> void:
	if dyes.is_empty() or DisplayServer.get_name() == "headless":
		return
	load_index()
	var sig: String = dye_sig(dyes, glow)
	var todo: Array[String] = []
	# R63K begin
	_mx()  # Run 63 K: the bake mutex exists before any lock (its static read null mid-run in W's walk)
	# R63K end
	_bake_mx.lock()
	for k: Variant in prebake_paths():
		var path: String = String(k)
		if not _bake_cache.has(path + "|" + sig) and ResourceLoader.exists(path):
			todo.append(path)
	_bake_mx.unlock()
	if todo.is_empty():
		return
	var d: Dictionary = dyes.duplicate(true)
	var g: Dictionary = glow.duplicate(true)
	_async_tasks.append(WorkerThreadPool.add_task(func() -> void:
		for path: String in todo:
			var src: Texture2D = load(path) as Texture2D
			if src != null:
				_bake_with(src, sig, d, g), false, "paperdoll prebake"))
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.get_node_or_null(^"PaperDollPrebake") == null:
		var w: _AsyncWait = _AsyncWait.new()
		w.name = "PaperDollPrebake"
		tree.root.add_child.call_deferred(w)


## True while a prebake_async thread runs.
static func prebaking() -> bool:
	for t: int in _async_tasks:
		if not WorkerThreadPool.is_task_completed(t):
			return true
	return false


## Collects the finished threads; a quit while one runs waits for it (a GDScript thread alive at exit crashes).
class _AsyncWait extends Node:
	func _process(_d: float) -> void:
		if not PaperDoll.prebaking():
			_finish()
			queue_free()

	func _exit_tree() -> void:
		_finish()

	func _finish() -> void:
		for t: int in PaperDoll._async_tasks:
			WorkerThreadPool.wait_for_task_completion(t)
		PaperDoll._async_tasks.clear()


static var _prebake_at: Dictionary = {}  ## signature -> how far prebake_step has gone through the strip index
static var prebaked: int = 0  ## tests: strips prebake_step baked
static var bakes: int = 0  ## tests: strips actually baked (a cache miss), by any path
static var baked_last: Array[String] = []  ## tests: the last strips baked


## Run 25 A (the gate: a reward's boots dyed every hero strip in one frame at the Yard's altar, 2.4 s): bakes ONE strip not yet in the cache
## for this dye set, through the same path _apply_dyes uses (same key), so a later equip finds them all baked. False when every strip is.
## The title's Preloader and the opening call it one strip at a time (Chain.prebake_rewards_step).
static func prebake_step(dyes: Dictionary, glow: Dictionary) -> bool:
	if dyes.is_empty():
		return false
	load_index()
	var sig: String = dye_sig(dyes, glow)
	var keys: Array = prebake_paths()
	var i: int = int(_prebake_at.get(sig, 0))
	# R63K begin
	_mx()  # Run 63 K: the bake mutex exists before any lock (its static read null mid-run in W's walk)
	# R63K end
	while i < keys.size():
		var path: String = String(keys[i])
		i += 1
		_bake_mx.lock()
		var done: bool = _bake_cache.has(path + "|" + sig)
		_bake_mx.unlock()
		if done or not ResourceLoader.exists(path):
			continue
		var src: Texture2D = load(path) as Texture2D
		if src == null:
			continue
		_prebake_at[sig] = i
		_bake_with(src, sig, dyes, glow)
		prebaked += 1
		return true
	_prebake_at[sig] = i
	return false


static var _prebake_paths: Array = []


## Every strip a hero may wear a dye on: the index's strips and the Fall's rim-lit copies (they share the approved masks, index_key).
static func prebake_paths() -> Array:
	if not _prebake_paths.is_empty():
		return _prebake_paths
	load_index()
	_prebake_paths = _index.keys().duplicate()
	var fall_dir: String = "res://assets/hero_fall_r15/"
	for f: String in DirAccess.get_files_at(fall_dir):
		if f.ends_with(".png") and has_strip(fall_dir + f) and not _prebake_paths.has(fall_dir + f):
			_prebake_paths.append(fall_dir + f)
	return _prebake_paths


static func _bake_with(src: Texture2D, sig: String, dyes: Dictionary, glow: Dictionary) -> Texture2D:
	var key: String = src.resource_path + "|" + sig
	# R63K begin
	_mx()  # Run 63 K: the bake mutex exists before any lock (its static read null mid-run in W's walk)
	# R63K end
	_bake_mx.lock()
	var had: Texture2D = _bake_cache.get(key, null) as Texture2D
	_bake_mx.unlock()
	if had != null:
		return had
	var e: Dictionary = _index.get(index_key(src.resource_path), {}) as Dictionary
	var mtex: Texture2D = load(String(e.get("mask", ""))) as Texture2D if ResourceLoader.exists(String(e.get("mask", ""))) else null
	if mtex == null:
		return null
	var img: Image = src.get_image()
	var mask: Image = mtex.get_image()
	if img == null or mask == null or img.get_size() != mask.get_size():
		return null
	if img.is_compressed():
		img.decompress()
	if mask.is_compressed():
		mask.decompress()
	img.convert(Image.FORMAT_RGBA8)
	mask.convert(Image.FORMAT_RGBA8)
	if dyes.has("boots") and F2Tunables.get_b(WingPose.ALIVE_ROW, true) and not BOOT_SKIP.has(src.resource_path.get_file().get_basename()):
		mask = grow_boot_region(mask, e.get("cell", Vector2i(64, 64)) as Vector2i, clip_anchor_y(src.resource_path))
	var out: Image = dye_image(img, mask, dyes, glow)
	var tex: ImageTexture = ImageTexture.create_from_image(out)
	_bake_mx.lock()
	bakes += 1
	baked_last.append(src.resource_path)
	if baked_last.size() > 16:
		baked_last.pop_front()
	_bake_cache[key] = tex
	_bake_mx.unlock()
	return tex


## Run 21 E (GG_WANTS F3, "they should look more attached and alive"; F2 BODY > R21 GEAR ALIVE): some drawings' masks call a whole boot
## "leather" (the bag's region), so the boot dye missed it (a brown boot under a dyed one). A leather patch (4-connected, inside one cell)
## lying wholly below the knee line (BOOT_TOP px above his feet) and no bigger than a boot joins the boots region. Pure (tests call it);
## tools/r21/e_gear_compose.py measures the same rule.
const BOOT_TOP: int = 17
const BOOT_MAX: int = 48
const LEATHER_KEY: int = 0x9c6a42
const COAT_KEY: int = 0x5b47c9  ## the bag hangs on the coat: a patch touching it is the bag
const TROUSERS_KEY: int = 0x14808a  ## a boot sits on a trouser leg
const BOOT_SKIP: Array[String] = ["swing"]  ## the rope swing's mask already puts its boot region on the coat: left alone
const BOOTS_RGB: Color = Color8(0xe0, 0x31, 0x4a)


static func clip_anchor_y(strip_path: String) -> int:
	var js: String = "res://data/anim/hero_pl/%s.json" % strip_path.get_file().get_basename()
	if not FileAccess.file_exists(js):
		return -1
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(js))
	if not d is Dictionary or not (d as Dictionary).has("anchor"):
		return -1
	return int(((d as Dictionary)["anchor"] as Array)[1])


static func grow_boot_region(mask: Image, cell: Vector2i, anchor_y: int) -> Image:
	if anchor_y < 0 or cell.x <= 0 or cell.y <= 0:
		return mask
	var w: int = mask.get_width()
	var h: int = mask.get_height()
	var b: PackedByteArray = mask.get_data()
	var seen: PackedByteArray = PackedByteArray()
	seen.resize(w * h)
	var grown: int = 0
	for i0: int in w * h:
		var o0: int = i0 * 4
		if seen[i0] != 0 or b[o0 + 3] != 255 or ((b[o0] << 16) | (b[o0 + 1] << 8) | b[o0 + 2]) != LEATHER_KEY:
			continue
		var cx: int = (i0 % w) / cell.x
		var comp: PackedInt32Array = PackedInt32Array([i0])
		seen[i0] = 1
		var k: int = 0
		var top: int = h
		var on_coat: bool = false
		var on_legs: bool = false
		while k < comp.size():
			var i: int = comp[k]
			k += 1
			var x: int = i % w
			var y: int = i / w
			top = mini(top, y % cell.y)
			for dxy: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var xx: int = x + dxy.x
				var yy: int = y + dxy.y
				if xx < 0 or yy < 0 or xx >= w or yy >= h or xx / cell.x != cx or yy / cell.y != y / cell.y:
					continue
				var j: int = yy * w + xx
				var oj: int = j * 4
				var kj: int = (b[oj] << 16) | (b[oj + 1] << 8) | b[oj + 2]
				if b[oj + 3] == 255 and kj == COAT_KEY:
					on_coat = true
				elif b[oj + 3] == 255 and kj == TROUSERS_KEY:
					on_legs = true
				if seen[j] == 0 and b[oj + 3] == 255 and ((b[oj] << 16) | (b[oj + 1] << 8) | b[oj + 2]) == LEATHER_KEY:
					seen[j] = 1
					comp.append(j)
		if top >= anchor_y - BOOT_TOP and comp.size() <= BOOT_MAX and not on_coat and on_legs:
			for j2: int in comp:
				b[j2 * 4] = BOOTS_RGB.r8
				b[j2 * 4 + 1] = BOOTS_RGB.g8
				b[j2 * 4 + 2] = BOOTS_RGB.b8
			grown += comp.size()
	if grown == 0:
		return mask
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)


## The dye on one strip (pure: tests call it). `dyes` region -> ramp name; `glow` region -> "sole".
static func dye_image(img: Image, mask: Image, dyes: Dictionary, glow: Dictionary = {}) -> Image:
	load_index()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var src_b: PackedByteArray = img.get_data()
	var m_b: PackedByteArray = mask.get_data()
	var o_b: PackedByteArray = src_b.duplicate()
	for region: Variant in dyes.keys():
		var rc: Color = _region_col.get(String(region), Color(0, 0, 0, 0)) as Color
		var rmp: Array[Color] = ramp(String(dyes[region]))
		if rc.a == 0.0 or rmp.is_empty():
			continue
		var rkey: int = (rc.r8 << 16) | (rc.g8 << 8) | rc.b8
		var pts: PackedInt32Array = PackedInt32Array()  # byte offsets of the region's pixels
		var seen: Dictionary = {}  # source colour key -> true
		var n: int = w * h
		for i: int in n:
			var o: int = i * 4
			if m_b[o + 3] != 255 or ((m_b[o] << 16) | (m_b[o + 1] << 8) | m_b[o + 2]) != rkey:
				continue
			pts.append(o)
			seen[(src_b[o] << 16) | (src_b[o + 1] << 8) | src_b[o + 2]] = true
		var src: Array = seen.keys()
		src.sort_custom(func(a: Variant, b: Variant) -> bool: return _lum(int(a)) < _lum(int(b)))
		var k: int = src.size()
		var lut: Dictionary = {}
		for j: int in k:
			lut[src[j]] = rmp[roundi(float(j) * float(rmp.size() - 1) / float(maxi(1, k - 1)))]
		var hi: Color = ramp_top(String(dyes[region]))
		var sole: bool = String(glow.get(String(region), "")) == "sole"
		var rim: bool = String(glow.get(String(region), "")) == "rim"
		for o: int in pts:
			var c: Color = lut[(src_b[o] << 16) | (src_b[o + 1] << 8) | src_b[o + 2]] as Color
			if sole:  # the lowest fill pixel of each column of the region (the pixel under it is not the region): 1 px glow
				var ob: int = o + w * 4
				if ob >= m_b.size() or m_b[ob + 3] != 255 or ((m_b[ob] << 16) | (m_b[ob + 1] << 8) | m_b[ob + 2]) != rkey:
					c = hi
			elif rim:  # Run 09 B5: the topmost fill pixel of each column of the region (light from above): 1 px glow
				var oa: int = o - w * 4
				if oa < 0 or m_b[oa + 3] != 255 or ((m_b[oa] << 16) | (m_b[oa + 1] << 8) | m_b[oa + 2]) != rkey:
					c = hi
			o_b[o] = c.r8
			o_b[o + 1] = c.g8
			o_b[o + 2] = c.b8
			o_b[o + 3] = 255
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, o_b)


static func _lum(k: int) -> float:
	return 0.299 * float((k >> 16) & 255) + 0.587 * float((k >> 8) & 255) + 0.114 * float(k & 255)


static func _same(a: Color, b: Color) -> bool:
	return a.r8 == b.r8 and a.g8 == b.g8 and a.b8 == b.b8


# ------------------------------------------------------------------ socket layers
func _add_layer(id: String, def: Dictionary) -> void:
	var spr_name: String = String(def.get("sprite", ""))
	if spr_name == "" or WEAPON_SPRITES.has(spr_name) or visual == null or visual.sprite == null:
		return
	if String(def.get("anim", "")) == "wings" and not F2Tunables.get_b(&"r9b_doll_wings", true):
		return  # F2 FX > WINGS ON HIS BACK OFF: AccessoryFx draws the Run 07 pair
	var path: String = GEAR_DIR + spr_name + ".json"
	if not FileAccess.file_exists(path):
		return
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not info is Dictionary:
		return
	var d: Dictionary = info as Dictionary
	var tex: Texture2D = load(String(d.get("png", ""))) as Texture2D
	if tex == null:
		return
	var cell: Array = d.get("cell", [tex.get_width(), tex.get_height()]) as Array
	var root: Array = d.get("root", [0, 0]) as Array
	var n: Sprite2D = Sprite2D.new()
	n.name = "Gear_%s" % id
	n.texture = tex
	n.centered = false
	n.region_enabled = true
	n.region_rect = Rect2(0, 0, float(cell[0]), float(cell[1]))
	n.texture_filter = visual.sprite.texture_filter
	var par: Node = visual.sprite.get_parent()
	par.add_child(n)
	_layers.append({"id": id, "sprite": spr_name, "socket": StringName(String(def.get("socket", "back"))), "z": String(def.get("z", "behind")),
		"node": n, "root": Vector2i(int(root[0]), int(root[1])), "cell": Vector2i(int(cell[0]), int(cell[1])), "gap": -1.0, "cell_i": 0,
		"anims": d.get("anims", {}), "pose_name": "", "feather": d.get("feather", {}), "shed_at": 0, "feathers": 0})
	if String(def.get("anim", "")) == "wings":
		_layers[_layers.size() - 1]["pose"] = WingPose.new()
		_stash_r36(_layers[_layers.size() - 1], spr_name)
		R38Wings.stash(_layers[_layers.size() - 1], spr_name)  # Run 38 U: the tucked, two-wing pair beside Run 36's
	_order_layer(_layers[_layers.size() - 1])


## Run 36 K (F2 AIR > R36 WINGS, rule K1): the redrawn wing pair (`<sprite>_r36.json`, tools/r36/k_wings.py) rides beside Run 35's drawings; _wing_variant swaps the
## layer's sheet, cell, root and anims when the row changes (a sheet that does not exist leaves the layer as it was).
func _stash_r36(L: Dictionary, spr_name: String) -> void:
	var path: String = GEAR_DIR + spr_name + "_r36.json"
	if not FileAccess.file_exists(path):
		return
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not info is Dictionary:
		return
	var d: Dictionary = info as Dictionary
	var tex: Texture2D = load(String(d.get("png", ""))) as Texture2D
	if tex == null:
		return
	var cell: Array = d.get("cell", [tex.get_width(), tex.get_height()]) as Array
	var root: Array = d.get("root", [0, 0]) as Array
	var an: Dictionary = (d.get("anims", {}) as Dictionary).duplicate(true)
	an["cells"] = d.get("cells", {})
	var so: Array = d.get("socket_offset", [0, 0]) as Array  # px the joint sits from the socket pixel, facing right (x < 0 = behind him): the shoulder blades, not the skull
	L["r36"] = {"tex": tex, "cell": Vector2i(int(cell[0]), int(cell[1])), "root": Vector2i(int(root[0]), int(root[1])), "anims": an, "bob": d.get("bob", []), "so": Vector2(float(so[0]), float(so[1]))}
	L["r35"] = {"tex": (L["node"] as Sprite2D).texture, "cell": L["cell"], "root": L["root"], "anims": L["anims"], "bob": [], "so": Vector2.ZERO}
	L["variant"] = "r35"


func _wing_variant(L: Dictionary) -> void:
	if not L.has("r36"):
		return
	var want: String = "r38" if (L.has("r38") and R38Wings.on()) else ("r36" if R36Kit.wings_on() else "r35")  # Run 38 U: F2 AIR > R38 WINGS
	if String(L.get("variant", "")) == want:
		return
	var v: Dictionary = L[want] as Dictionary
	L["variant"] = want
	(L["node"] as Sprite2D).texture = v["tex"] as Texture2D
	L["cell"] = v["cell"]
	L["root"] = v["root"]
	L["anims"] = v["anims"]
	L["so"] = v["so"]
	L["cell_i"] = 0
	L["dy"] = 0


func _order_layer(L: Dictionary) -> void:
	var n: Sprite2D = L["node"] as Sprite2D
	var par: Node = n.get_parent()
	var body: Array[AnimatedSprite2D] = _body_sprites()
	if String(L["z"]) == "front":
		var top: int = 0
		for c: Node in par.get_children():
			if c == visual.sprite or str(c.name) == "BodySword":
				top = maxi(top, c.get_index())
		par.move_child(n, mini(top + 1, par.get_child_count() - 1))
	else:
		var low: int = par.get_child_count()
		for s: AnimatedSprite2D in body:
			low = mini(low, s.get_index())
		par.move_child(n, clampi(low, 0, par.get_child_count() - 1))


func _clear_layers() -> void:
	for L: Dictionary in _layers:
		var n: Sprite2D = L["node"] as Sprite2D
		if is_instance_valid(n):
			n.queue_free()
	_layers.clear()


## The socket on the drawing on screen, hero-local px (the TOP-LEFT of the socket pixel, mirrored by facing), or Vector2.INF.
## Feet come from the legs cut while the body is split; the rest from the upper / full drawing.
func socket_local(socket_name: StringName) -> Vector2:
	if visual == null:
		return Vector2.INF
	var order: Array[AnimatedSprite2D] = []
	var body: Array[AnimatedSprite2D] = _body_sprites()
	var lg: AnimatedSprite2D = body[1] if body.size() > 1 and body[1].visible else null
	if FOOT_SOCKETS.has(socket_name) and lg != null:
		order.append(lg)
	order.append(visual.sprite)
	if lg != null and not order.has(lg):
		order.append(lg)
	for s: AnimatedSprite2D in order:
		var p: Vector2 = _socket_on(s, socket_name)
		if p != Vector2.INF:
			return p
	return Vector2.INF


func _socket_on(s: AnimatedSprite2D, socket_name: StringName) -> Vector2:
	if s == null or s.sprite_frames == null or not s.visible:
		return Vector2.INF
	var at: AtlasTexture = s.sprite_frames.get_frame_texture(s.animation, s.frame) as AtlasTexture
	if at == null:
		return Vector2.INF
	var src: Texture2D = _orig.get(at, at.atlas) as Texture2D
	if src == null:
		return Vector2.INF
	var size: Vector2 = at.region.size
	var idx: int = int(roundf(at.region.position.x / maxf(1.0, size.x)))
	var d: Dictionary = drawing_sockets(src.resource_path, idx)
	if not d.has(String(socket_name)):
		return Vector2.INF
	var p: Array = d[String(socket_name)] as Array
	var px: float = float(p[0])
	if s.flip_h:
		px = size.x - 1.0 - px
	var tl: Vector2 = s.position + s.offset - (size * 0.5 if s.centered else Vector2.ZERO)
	return tl + Vector2(px, float(p[1]))


func update_layers() -> void:
	if visual == null or visual.sprite == null:
		return
	var left: bool = visual.sprite.flip_h
	for L: Dictionary in _layers:
		var n: Sprite2D = L["node"] as Sprite2D
		if not is_instance_valid(n):
			continue
		_wing_variant(L)  # Run 36 K
		var sp: Vector2 = socket_local(L["socket"] as StringName)
		if sp == Vector2.INF:
			n.visible = false
			L["gap"] = -1.0
			continue
		var root: Vector2i = L["root"]
		var cell: Vector2i = L["cell"]
		var rx: float = float(cell.x - 1 - root.x) if left else float(root.x)
		n.flip_h = left
		n.region_rect = Rect2(float(int(L["cell_i"]) * cell.x), 0.0, float(cell.x), float(cell.y))
		n.position = sp - Vector2(rx, float(root.y)) + Vector2(0.0, float(L.get("dy", 0)))  # Run 21 E: the wing's 1 px follow-through
		if L.has("so"):  # Run 36 K: the joint a few px below and behind the socket (mirrored by facing)
			var so: Vector2 = L["so"] as Vector2
			n.position += Vector2(-so.x if left else so.x, so.y)
		n.use_parent_material = visual.sprite.use_parent_material
		n.visible = visual.sprite.visible
		if L.has("pose"):
			n.self_modulate = WingFlightFx.tint(visual.hero)  # Run 35 M (AIR > R35 WINGS): lit while the wings lift him, dim in a glide
		# the gap, measured back from what is drawn: where the root pixel landed vs the socket pixel
		var landed: Vector2 = n.position + Vector2(rx, float(root.y)) - (Vector2(-(L["so"] as Vector2).x if left else (L["so"] as Vector2).x, (L["so"] as Vector2).y) if L.has("so") else Vector2.ZERO)
		L["gap"] = landed.distance_to(sp)


## The layers' poses advance once per physics tick (after the hero moved: process_physics_priority 1000), so tapes and live play match.
func _physics_process(_delta: float) -> void:
	if _layers.is_empty() or visual == null:
		return
	for L: Dictionary in _layers:
		if L.has("pose"):
			_wing_variant(L)  # Run 36 K
			var wp: WingPose = L["pose"] as WingPose
			var r: Array = wp.step(visual.hero, L["anims"] as Dictionary)
			L["pose_name"] = String(r[0])
			L["cell_i"] = int(r[1])
			_r21e_follow(L, wp)
			_wing_fx_tick(L)  # Run 35 M (AIR > R35 WINGS): the held wing's streaks
			if wp.flaps != int(L.get("shed_at", 0)):  # a new beat: one feather every WingFeather.EVERY_BEATS beats (GG: not a screen of feathers)
				L["shed_at"] = wp.flaps
				if wp.flaps % WingFeather.EVERY_BEATS == 1 % WingFeather.EVERY_BEATS:
					_shed(L)


## Run 21 E (F2 BODY > R21 GEAR ALIVE): the wings trail his body by a pixel: when the back socket moves up or down (the run's bob, a
## landing) the wing follows a tick late (1 px, never more: the root stays on his back), and a landing from the air dips it 1 px for a
## couple of ticks more (the weight settling). OFF: pinned exactly (Run 20).
func _r21e_follow(L: Dictionary, wp: WingPose) -> void:
	if not F2Tunables.get_b(WingPose.ALIVE_ROW, true):
		L["dy"] = 0
		return
	var sp: Vector2 = socket_local(L["socket"] as StringName)
	if sp == Vector2.INF:
		L["dy"] = 0
		return
	var prev: float = float(L.get("sy", sp.y))
	var dy: int = clampi(roundi(prev - sp.y), -1, 1)
	if wp.pose_alive == &"land":
		dy = 1
	elif not (String(L.get("variant", "")) in ["r36", "r38"]) and F2Tunables.get_b(WingPose.BEAT_ROW, true) and String(L.get("pose_name", "")) == "flap" and visual != null and visual.hero != null and visual.hero.is_flying():
		dy = 1 if int(L.get("cell_i", -1)) == 2 else (-1 if int(L.get("cell_i", -1)) == 0 else dy)  # Run 22 A: the wing dips 1 px at the bottom of the stroke, lifts 1 px at the top
	L["dy"] = dy
	L["sy"] = sp.y


## Run 35 M (rule M3): the wing tip's world position in this flap drawing (the opaque pixel farthest from the wing root), for the wake
## WingFlightFx leaves on each downbeat while the wings lift him.
func _wing_fx_tick(L: Dictionary) -> void:
	var h: Hero = visual.hero
	if h == null:
		return
	if String(L.get("variant", "")) in ["r36", "r38"]:  # Run 36 K: no wake behind the wing (an old one ends)
		WingFlightFx.tick(h, Vector2.ZERO, -1, "")
		return
	var n: Sprite2D = L["node"] as Sprite2D
	var cell: Vector2i = L["cell"]
	var ci: int = int(L.get("cell_i", 0))
	var tip: Vector2 = WingFlightFx.tip_of(n.texture, ci, cell, L["root"] as Vector2i)
	if n.flip_h:
		tip.x = float(cell.x - 1) - tip.x
	WingFlightFx.tick(h, n.global_position + tip, ci, String(L.get("pose_name", "")))


## Run 35 M (AIR > R35 WINGS): the body rides the beat, 1 px up on the downstroke, on the drawing the wing is about to be pinned to (the visual sets its
## offset afresh every frame, so this never accumulates).
func _wing_bob() -> void:
	var h: Hero = visual.hero if visual != null else null
	if h == null or visual.sprite == null or not fly_pose_on:
		return
	for L: Dictionary in _layers:
		if L.has("pose"):
			if String(L.get("variant", "")) in ["r36", "r38"]:  # Run 36 K: pulled up on the downstroke (the json's bob row)
				visual.sprite.offset.y += float(R36Kit.bob_px((L["r36"] as Dictionary)["bob"] as Array, int(L.get("cell_i", 0)), h.is_flying(), String(L.get("pose_name", ""))))
				return
			visual.sprite.offset.y += float(WingFlightFx.bob_px(h, int(L.get("cell_i", 0)), String(L.get("pose_name", ""))))
			return


func _shed(L: Dictionary) -> void:
	if String(L.get("variant", "")) in ["r36", "r38"]:
		return  # Run 36 K (rule K1): no shed feathers, the wing is the only flight picture
	if WingFlightFx.on():
		return  # Run 35 M (AIR > R35 WINGS; lead: no vertical drips): the wing tip's wake replaces the shed feathers (3 x 6 px cream dashes fell straight down)
	var fe: Dictionary = L.get("feather", {}) as Dictionary
	var h: Hero = visual.hero
	if fe.is_empty() or h == null:
		return
	var sp: Vector2 = socket_local(&"back")
	if sp == Vector2.INF:
		return
	var cell: Vector2i = L["cell"]
	var rc: Array = fe.get("rect", [0, 0, 3, 6]) as Array
	var reg: Rect2 = Rect2(float(int(fe["cell"]) * cell.x + int(rc[0])), float(rc[1]), float(rc[2]), float(rc[3]))
	var n: Sprite2D = L["node"] as Sprite2D
	var at: Vector2 = n.get_parent().to_global(sp) if n.get_parent() is Node2D else h.global_position + sp
	var made: Array[WingFeather] = WingFeather.shed(h, at + Vector2(float(-14 * h.facing), -10.0), n.texture, reg, 1)
	L["feathers"] = int(L.get("feathers", 0)) + made.size()


func _process(_delta: float) -> void:
	if not _layers.is_empty():
		_fly_pose()
		_wing_bob()
		update_layers()


## Run 09 B (GG: "add a better animation while flying, it looks a little awkward"): while the wings lift him or he glides (and no move
## holds a drawing of its own), the body shows the apex hang drawings FLY_DRAWINGS, cycled gently (body upright, legs trailing, arms
## relaxed: picked by eye on proofs/r9/b6/fly_pose_candidates.png), instead of the tucked rise / flailing fall. Runs after the visual
## picked its drawing this frame, before the wings are pinned to it. F2 FX > FLIGHT POSE OFF = the rise / fall drawings.
const FLY_CLIP: StringName = &"apex"
const FLY_DRAWINGS: Array[int] = [2, 3, 4, 3]
const FLY_HOLD_F: int = 10
var fly_pose_on: bool = false  ## tests


func _fly_pose() -> void:
	fly_pose_on = false
	var h: Hero = visual.hero if visual != null else null
	var s: AnimatedSprite2D = visual.sprite if visual != null else null
	if h == null or s == null or s.sprite_frames == null or not s.sprite_frames.has_animation(FLY_CLIP):
		return
	if not (h.is_flying() or h.is_gliding()) or visual.is_holding_drawing() or not F2Tunables.get_b(&"r9b_fly_pose", true):
		return
	var lg: Variant = visual.get(&"legs")
	if lg is AnimatedSprite2D:
		(lg as AnimatedSprite2D).visible = false
	if visual.get(&"_split") != null:
		visual.set(&"_split", false)
	var k: int = FLY_DRAWINGS[(Engine.get_physics_frames() / FLY_HOLD_F) % FLY_DRAWINGS.size()]
	if s.animation != FLY_CLIP:
		s.animation = FLY_CLIP
	s.frame = clampi(k, 0, s.sprite_frames.get_frame_count(FLY_CLIP) - 1)
	s.pause()
	if visual.has_method(&"_apply_offset"):
		visual.call(&"_apply_offset")
	fly_pose_on = true

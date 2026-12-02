class_name R58TutorialArt
extends Node2D
## Run 58 lane Y: the drawn place over lane T's grey tutorial rooms (row WORLD > R58 TUTORIAL; it exists only inside T's
## rooms/story/tutorial58/ scene, so nothing of it is built with the row OFF). Father's old drill yard on the stepped terraces behind the
## town's last houses, at dusk, abandoned since the rot (docs/goal58/TUTORIAL_ART.md).
##
## T's scene calls `R58TutorialArt.dress(self)` once in _ready. This node reads ONLY groups and metas on T's nodes (the handshake in
## docs/goal58/TUTORIAL_DESIGN.md section 7) and never moves, frees or edits them:
##   r58t_ground  StaticBody2D + RectangleShape2D children -> paving with a lit top edge exactly over each rect (ledges get corbels)
##   r58t_oneway  one-way layers (rects) -> timber planks on iron brackets
##   r58t_gate    T's gate: `state` (0 closed / 1 opening / 2 open), `reps_done`, `reps_needed` -> the portcullis + its lamps
##   r58t_plate   meta `cap` (hint-table cap id) or `action`, meta `picto` -> a drawn notice board with the cap and a pictogram
##   r58t_trainer meta `kind` -> the trainer's drawing (TutorialTrainerArt), following the node every frame
##   r58t_grey    T's grey drawings: hidden while this art is up
##   r58t_lesson  one Node2D per room, meta `index`, `x0`, `x1` -> the room's back wall and landmark
## The bands (sky + far, mid) are drawn by BandSet from the camera's left edge in whole px (screen x = x - round(left * rate)).
## Every picture is 1:1, Nearest, alpha 0 or 255; nothing here collides.

const NODE_NAME: String = "R58TutorialArt"
const PLACE_JSON: String = "res://art/arenas/tutorial58/place.json"
const KIT_DIR: String = "res://assets/world/tutorial58/"
const FLOOR_LINE: float = 320.0

static var place_path: String = PLACE_JSON  ## tests point it elsewhere
static var last: R58TutorialArt = null  ## tests and probes

var room: Node2D = null
var cfg: Dictionary = {}
var bands: BandSet = null
var built: Dictionary = {}  ## what was dressed: kind -> count (tests, the lane's probe)
var grey_hidden: int = 0
var room_count: int = 0  ## T's lesson rooms (the bands' rates fit them)
var timing: Dictionary = {}  ## phase -> microseconds (the worst frame at the room's start: the lane's probe reads it)
var _textures: Dictionary = {}  ## path -> Texture2D
var _images: Dictionary = {}  ## path -> Image (for composing the ground)
var _gates: Array[GateArt] = []
var oneway_rects: Array[Rect2] = []
var ground_rects: Array[Rect2] = []
var _buckets: Dictionary = {}  ## room index -> {group: [nodes]}
var _dressed: Dictionary = {}  ## room index -> true
var _seen_trainers: Dictionary = {}  ## instance id -> true (a lesson may make its trainers when its room starts)
var _scan_f: int = 0
var _drawn: Dictionary = {}  ## trainer instance id -> true when this art draws it
var _pending: Dictionary = {}  ## paths requested on the loader thread
var _band_wait: Array[Dictionary] = []  ## bands still on the loader thread
var threaded: bool = DisplayServer.get_name() != "headless"  ## headless (the suites, the bots' capture-free walks): every load in the call (the dummy renderer cannot take a thread's texture)
var _trainers: Array[TrainerArt] = []
# R59Y begin: Run 59 lane Y (row WORLD > R59 TUTORIAL PASS): the one kit (R59Kit); false = Run 58 exactly
var r59: bool = false
var _r59_frames: Dictionary = {}  ## room index -> its frames' holder (the gallows / beams / chains its hanging pieces hang from)
var r59_plank_rects: Array[Rect2] = []  ## the plank runs drawn (R59Kit.planks), for their posts
var _r59_posts_from: int = 0
# R59Y end
# R63W begin: Run 63 W (WORLD > R63 YARD): three backdrops and a kit per room (art/arenas/yard63/place63.json through R63Yard); false = today exactly
var r63: bool = false
var r63_place: Dictionary = {}
var r63_ids: Dictionary = {}  ## room index -> its id (T's lesson nodes)
var r63_bands: R63Yard.Bands = null
var _r63_room_k: int = -1  ## the room being dressed: its kit's tex swaps apply only inside it
# R63W end


## Dresses T's tutorial scene once. Returns the art node (null when there is no room).
static func dress(target: Node2D) -> R58TutorialArt:
	if target == null or target.has_meta(&"r58y_no_art"):  # (the lane's grey-only film sets it; nothing else does)
		return null
	var have: R58TutorialArt = target.get_node_or_null(NodePath(NODE_NAME)) as R58TutorialArt
	if have != null:
		return have
	var art: R58TutorialArt = R58TutorialArt.new()
	art.name = NODE_NAME
	target.add_child(art)
	art.build(target)  # the room the camera is in now; the others one a frame (_process)
	last = art
	return art


static func read_place() -> Dictionary:
	if not FileAccess.file_exists(place_path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(place_path))
	return v as Dictionary if v is Dictionary else {}


func build(target: Node2D) -> void:
	room = target
	cfg = read_place()
	built = {}
	var t0: int = Time.get_ticks_usec()
	room_count = _group(&"r58t_lesson").size()
	r59 = R59Scope.tutorial()  # R59Y
	# R63W begin
	r63 = false
	if R63Yard.on() and r59 and room != null:
		var lv: Variant = room.get(&"layout")
		r63 = lv is Dictionary and bool((lv as Dictionary).get("r63_yard", false))  # only T's nine-room table (a test's own room never)
	if r63:
		r63_place = R63Yard.read_place()
		for n: Node in _group(&"r58t_lesson"):
			r63_ids[int(n.get_meta(&"index", -1))] = String(n.get_meta(&"id", ""))
	# R63W end
	_build_bands()
	_preload()
	_collect()
	timing["setup"] = Time.get_ticks_usec() - t0
	# the room he starts in is dressed on the NEXT frame (_process), so the scene's first frame does not carry the setup and the room
	# together (the worst frame at the room's start: two ~20 ms frames, not one ~50 ms); T's grey of a room goes when that room is dressed


## T's grey drawings hidden. A node that is also a trainer, plate or gate draws ITSELF (its children are its hurtbox and logic): only its own
## drawing goes (self_modulate alpha 0), never its visibility (the art reads is_visible_in_tree, and hiding a parent would hide its children).
func _hide_grey() -> void:
	for n: Node in _group(&"r58t_grey"):
		var ci: CanvasItem = n as CanvasItem
		if ci == null:
			continue
		if n.is_in_group(&"r58t_trainer") or n.is_in_group(&"r58t_plate") or n.is_in_group(&"r58t_gate"):
			if n.is_in_group(&"r58t_trainer") and not _drawn.has(n.get_instance_id()):
				continue  # a kind this art has no drawing for yet keeps T's own drawing (never an invisible trainer)
			if ci.self_modulate.a > 0.0:
				ci.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
				grey_hidden += 1
		elif ci.visible:
			ci.visible = false
			grey_hidden += 1


## Every room at once (tests, the preview): the game dresses one room a frame as the camera nears it (the worst frame stays small).
func dress_all() -> void:
	while not _band_wait.is_empty():
		_band_wait_block()
	for k: Variant in _buckets.keys():
		dress_room(int(k))
	_hide_grey()
	if r59:  # R59Y
		r59_refresh_frames()


## Every picture place.json names, requested on a loader thread at setup: rooms dressed in later frames find them loaded.
func _preload() -> void:
	var names: Array[String] = []
	for k: String in ["plank", "post", "corbel", "gate", "lamp_dark", "lamp_lit", "arch", "pier", "board", "mud", "pit_back"]:
		if cfg.has(k) and String(cfg[k]) != "":
			names.append(String(cfg[k]))
	for k2: String in ["pave", "face"]:
		for v: Variant in cfg.get(k2, []) as Array:
			names.append(String(v))
	for rv: Variant in (cfg.get("rooms_by_id", {}) as Dictionary).values():
		for p: Variant in (rv as Dictionary).get("pieces", []) as Array:
			names.append(String((p as Dictionary).get("png", "")))
	for sv: Variant in (cfg.get("trainers", {}) as Dictionary).values():
		var s: Dictionary = sv as Dictionary
		for fv: Variant in (s.get("frames", {}) as Dictionary).values():
			names.append(String(fv))
		for k3: String in ["angle_sheet", "arm_sheet"]:
			if s.has(k3):
				names.append(String(s[k3]))
	for n: String in names:
		var path: String = n if n.begins_with("res://") else KIT_DIR + n
		if threaded and n != "" and not _textures.has(path) and ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
			ResourceLoader.load_threaded_request(path, "Texture2D")
			_pending[path] = true


## A threaded request's texture; a plain load when the thread gave nothing (a request already taken, a cache race in tests).
func _threaded_get(path: String) -> Texture2D:
	var t: Texture2D = ResourceLoader.load_threaded_get(path) as Texture2D
	return t if t != null else load(path) as Texture2D


func _band_wait_block() -> void:
	for d: Dictionary in _band_wait:
		var path: String = String(d.get("png", ""))
		_textures[path] = _threaded_get(path)  # waits for the loader thread
		_add_band(d, _textures[path] as Texture2D)
	_band_wait.clear()


func _room_of(x: float) -> int:
	return int(floorf(x / 640.0))


## T's nodes sorted into their rooms by x (a rect by its left edge, a node by its position).
func _collect() -> void:
	_buckets = {}
	for g: StringName in [&"r58t_lesson", &"r58t_ground", &"r58t_oneway", &"r58t_gate", &"r58t_plate", &"r58t_trainer"]:
		for n: Node in _group(g):
			var x: float = 0.0
			if g == &"r58t_lesson":
				x = float((n as Node2D).get_meta(&"x0", (n as Node2D).global_position.x)) + 1.0
			elif g == &"r58t_ground" or g == &"r58t_oneway":
				var rs: Array[Rect2] = _rects(n)
				x = (rs[0].position.x + global_position.x) if not rs.is_empty() else (n as Node2D).global_position.x
			else:
				x = (n as Node2D).global_position.x - (8.0 if g == &"r58t_gate" else 0.0)
			var k: int = _room_of(x)
			if not _buckets.has(k):
				_buckets[k] = {}
			var b: Dictionary = _buckets[k] as Dictionary
			if not b.has(g):
				b[g] = []
			(b[g] as Array).append(n)


func dress_room(k: int) -> void:
	if not _buckets.has(k) or _dressed.has(k):
		return
	_dressed[k] = true
	var t0: int = Time.get_ticks_usec()
	_r63_room_k = k  # R63W
	var b: Dictionary = _buckets[k] as Dictionary
	for n: Variant in b.get(&"r58t_lesson", []) as Array:
		_dress_lesson(n as Node2D)
	for n: Variant in b.get(&"r58t_ground", []) as Array:
		_dress_ground(n as Node)
	var first_layer: int = oneway_rects.size()
	for n: Variant in b.get(&"r58t_oneway", []) as Array:
		_dress_oneway(n as Node)
	if r59:  # R59Y: the plank runs stand on timber posts
		R59Kit.plank_posts(self, _r59_posts_from)
		_r59_posts_from = r59_plank_rects.size()
	else:
		_posts(first_layer)
	for n: Variant in b.get(&"r58t_gate", []) as Array:
		_dress_gate(n as Node2D)
	for n: Variant in b.get(&"r58t_plate", []) as Array:
		_dress_plate(n as Node2D)
	for n: Variant in b.get(&"r58t_trainer", []) as Array:
		_dress_trainer(n as Node2D)
	if r59:  # R59Y: every hanging piece hangs from something drawn (N8)
		_r59_build_frames(k)
	_r63_room_k = -1  # R63W
	_hide_grey()
	timing["room_%d" % k] = Time.get_ticks_usec() - t0


func _process(_delta: float) -> void:
	_scan_f += 1
	if not _band_wait.is_empty() and _bands_pending():
		return  # no room is dressed (T's grey stays) until the sky and the far are in place: never a frame of neither
	if _scan_f % 20 == 0:
		_late_trainers()
		_hide_grey()  # T may draw new grey pieces when a lesson starts (the walk 13:30 counted greys still drawn)
		if r59:  # R59Y: frames follow their pieces
			r59_refresh_frames()
	if _dressed.size() >= _buckets.size() or bands == null:
		return
	var k: int = _room_of(bands.left_edge() + 320.0)
	for j: int in [k, k + 1, k - 1, k + 2]:
		if _buckets.has(j) and not _dressed.has(j):
			dress_room(j)  # one room a frame at most
			return
	for kk: Variant in _buckets.keys():  # the rest, one a frame, so the far rooms are ready before he gets there
		if not _dressed.has(int(kk)):
			dress_room(int(kk))
			return


## Only this room's nodes (a test or a second room in the tree never leaks in: Run 25 lesson 5).
func _group(g: StringName) -> Array[Node]:
	var out: Array[Node] = []
	if room == null or not room.is_inside_tree():
		return out
	for n: Node in room.get_tree().get_nodes_in_group(g):
		if room.is_ancestor_of(n):
			out.append(n)
	return out


func _count(kind: String) -> void:
	built[kind] = int(built.get(kind, 0)) + 1


func tex(file: String) -> Texture2D:
	# R63W begin: inside a room being dressed, its kit's recolours stand in for the shared kit files
	if r63 and _r63_room_k >= 0:
		file = String((R63Yard.room_cfg(r63_place, String(r63_ids.get(_r63_room_k, ""))).get("swap", {}) as Dictionary).get(file, file))
	# R63W end
	var path: String = file if file.begins_with("res://") else KIT_DIR + file
	if _textures.has(path):
		return _textures[path] as Texture2D
	var t: Texture2D = null
	if _pending.has(path):
		_pending.erase(path)
		t = _threaded_get(path)  # finished on the loader thread, or waited for here
	elif ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_textures[path] = t
	return t


func img(file: String) -> Image:
	var path: String = file if file.begins_with("res://") else KIT_DIR + file
	if _images.has(path):
		return _images[path] as Image
	var t: Texture2D = tex(path)
	var im: Image = t.get_image() if t != null else null
	if im != null:
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
	_images[path] = im
	return im


func sprite(t: Texture2D, pos: Vector2, z: int, nm: String) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	sp.name = nm
	sp.texture = t
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = pos.round()
	sp.z_index = z
	add_child(sp)
	return sp


## A whole-pixel hash for picking variants (the same room always looks the same).
static func pick(x: int, n: int, salt: int = 0) -> int:
	if n <= 1:
		return 0
	var h: int = (x * 73856093) ^ (salt * 19349663)
	return posmod(h ^ (h >> 13), n)


# ---------------------------------------------------------------- bands

func _build_bands() -> void:
	bands = BandSet.new()
	bands.name = "Bands"
	add_child(bands)
	# R63W begin: three sets, each clipped to its rooms (the BandSet stays, empty: its left edge drives the dressing)
	if r63 and not r63_place.is_empty():
		_r63_build_bands()
		return
	# R63W end
	for b: Variant in cfg.get("bands", []) as Array:
		var d: Dictionary = b as Dictionary
		var path: String = String(d.get("png", ""))
		if path == "" or not ResourceLoader.exists(path):
			continue
		if ResourceLoader.has_cached(path) or not threaded:
			_add_band(d, tex(path))
		else:
			ResourceLoader.load_threaded_request(path, "Texture2D")  # the far and the mid are the biggest pictures: off the first frame
			_band_wait.append(d)


func _add_band(d: Dictionary, t: Texture2D) -> void:
	if t == null:
		return
	if bool(d.get("fit", false)) and room_count > 1:  # the band crosses exactly from the first room to the last, however many T has
		d = d.duplicate()
		d["rate"] = maxf(0.0, float(t.get_width()) - 640.0) / (640.0 * float(room_count - 1))
	bands.add_band(t, d)
	bands.place_all()
	_count("band")


## The bands still loading: true while any is; each one that has finished is put in place (whole frame order kept by z).
func _bands_pending() -> bool:
	var left: Array[Dictionary] = []
	for d: Dictionary in _band_wait:
		var path: String = String(d.get("png", ""))
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED:
			_textures[path] = _threaded_get(path)
			_add_band(d, _textures[path] as Texture2D)
		elif ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_add_band(d, tex(path))
		else:
			left.append(d)
	_band_wait = left
	return not _band_wait.is_empty()


# ---------------------------------------------------------------- rooms: back wall + landmark

func _dress_lesson(l: Node2D) -> void:
	if l == null:
		return
	var idx: int = int(l.get_meta(&"index", -1))
	var x0: float = float(l.get_meta(&"x0", 640.0 * float(idx)))
	var fy: float = float(l.get_meta(&"floor", FLOOR_LINE))
	var rid: String = String(l.get_meta(&"id", ""))
	var byid: Dictionary = cfg.get("rooms_by_id", {}) as Dictionary
	var r: Dictionary = {}
	if byid.has(rid):
		r = byid[rid] as Dictionary
	else:
		var rooms: Array = cfg.get("rooms", []) as Array
		if idx < 0 or idx >= rooms.size():
			return
		r = rooms[idx] as Dictionary
	var swap: Dictionary = (R59Kit.cfg(self).get("wall_swap", {}) as Dictionary) if r59 else {}  # R59Y: the calmer, lighter walls (N9)
	# R63W begin: the room's own back walls and landmark (place63.json)
	if r63:
		var rc: Dictionary = R63Yard.room_cfg(r63_place, rid)
		if rc.has("pieces"):
			r = rc
			byid = {rid: rc}
	# R63W end
	for p: Variant in r.get("pieces", []) as Array:
		var d: Dictionary = p as Dictionary
		var t: Texture2D = tex(String(swap.get(String(d.get("png", "")), String(d.get("png", "")))))
		if t == null:
			continue
		# a piece stands on its bottom: "y" is its bottom line relative to the room's floor (2 = under the paving's lip), "x" its left edge
		var by: float = (fy + float(d.get("y", 2))) if byid.has(rid) else float(d.get("y", FLOOR_LINE))
		var pos: Vector2 = Vector2(x0 + float(d.get("x", 0)), by - float(t.get_height()))
		var psp: Sprite2D = sprite(t, pos - global_position, int(d.get("z", -20)), "Room%d_%s" % [idx, String(d.get("name", "piece"))])
		if r63:  # R63W: the set's evening light on the walls (dusk cooler, nightfall darker); trainers and plates keep their own colours
			psp.modulate = _r63_tint(idx)
		_count("piece")


# ---------------------------------------------------------------- ground

## The rects of a body's RectangleShape2D children in this node's space.
func _rects(body: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for c: Node in body.get_children():
		var cs: CollisionShape2D = c as CollisionShape2D
		if cs == null or cs.disabled or not (cs.shape is RectangleShape2D):
			continue
		var sz: Vector2 = (cs.shape as RectangleShape2D).size
		var gp: Vector2 = cs.global_position - global_position
		out.append(Rect2((gp - sz * 0.5).round(), sz.round()))
	return out


func _dress_ground(body: Node) -> void:
	var kind: String = String(body.get_meta(&"kind", "")) if body.has_meta(&"kind") else ""
	if kind == "pit":
		for r: Rect2 in _rects(body):
			_dress_pit(r)
		return
	if kind == "layer":  # T's solid plank layer (the drop room, the exam): planks on posts, never paving
		for r: Rect2 in _rects(body):
			ground_rects.append(r)
			if r59:  # R59Y: one continuous timber run (N10)
				R59Kit.planks(self, r)
			else:
				_planks(r)
			oneway_rects.append(r)
		return
	for r: Rect2 in _rects(body):
		ground_rects.append(r)
		_tile_ground(r)
		_count("ground")
		if _raised(r):
			_corbels(r)


## The paving over a rect as tiles (no image work at run time: a room costs a few sprites): a lit top course of flagstone runs (pave_*.png,
## 128 px variants picked by a hash of x) and the cut-stone face courses under it (face_*.png), each clipped to the rect and to the view's
## bottom (y 360). One Node2D "Ground_x_y" holds a rect's tiles at the rect's top-left.
func _tile_ground(r: Rect2) -> void:
	var holder: Node2D = Node2D.new()
	holder.name = "Ground_%d_%d" % [int(r.position.x), int(r.position.y)]
	holder.position = r.position
	holder.z_index = -5
	add_child(holder)
	if r63:  # R63W
		holder.modulate = _r63_tint(_room_of(r.position.x + global_position.x))
	var paves: Array = cfg.get("pave", ["pave_0.png"]) as Array
	var faces: Array = cfg.get("face", ["face_0.png"]) as Array
	# R63W begin: the room's own ground course; a raised piece (a terrace step) in its kit's raise face
	if r63:
		var gk: Array = _r63_ground(r)
		if not gk.is_empty():
			paves = gk[0] as Array
			faces = gk[1] as Array
	# R63W end
	var w: float = r.size.x
	var h: float = minf(r.size.y, 360.0 - r.position.y)
	var gx: int = int(r.position.x + global_position.x)
	var x: float = 0.0
	while x < w:
		var top: Texture2D = tex(String(paves[pick(gx + int(x), paves.size(), 1)]))
		if top == null:
			return
		var tw: float = minf(float(top.get_width()), w - x)
		var th: float = minf(float(top.get_height()), h)
		_tile(holder, top, Vector2(x, 0.0), Rect2(0.0, 0.0, tw, th))
		var y: float = th
		while y < h:
			var f: Texture2D = tex(String(faces[pick(gx + int(x), faces.size(), 7 + int(y))]))
			if f == null:
				break
			var fh: float = minf(float(f.get_height()), h - y)
			_tile(holder, f, Vector2(x, y), Rect2(0.0, 0.0, minf(float(f.get_width()), tw), fh))
			y += fh
		x += tw


func _tile(holder: Node2D, t: Texture2D, pos: Vector2, region: Rect2) -> void:
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = t
	sp.centered = false
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.region_enabled = true
	sp.region_rect = region
	sp.position = pos
	holder.add_child(sp)


## (Kept for tools: the paving over a rect as one image.) The paving over a rect: a lit top course (pave_*.png, 64 px wide variants) and the cut-stone face under it (face_*.png), clipped to the rect.
func _compose_ground(r: Rect2) -> Image:
	var w: int = int(r.size.x)
	var h: int = int(r.size.y)
	if w <= 0 or h <= 0:
		return null
	var out: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var paves: Array = cfg.get("pave", ["pave_0.png"]) as Array
	var faces: Array = cfg.get("face", ["face_0.png"]) as Array
	var x: int = 0
	var gx: int = int(r.position.x + global_position.x)
	while x < w:
		var top: Image = img(String(paves[pick(gx + x, paves.size(), 1)]))
		if top == null:
			return null
		var tw: int = mini(top.get_width(), w - x)
		var th: int = mini(top.get_height(), h)
		out.blit_rect(top, Rect2i(0, 0, tw, th), Vector2i(x, 0))
		var y: int = th
		while y < h:
			var f: Image = img(String(faces[pick(gx + x, faces.size(), 7 + y)]))
			if f == null:
				break
			var fh: int = mini(f.get_height(), h - y)
			out.blit_rect(f, Rect2i(0, 0, mini(f.get_width(), tw), fh), Vector2i(x, y))
			y += fh
		x += tw
	return out


## A rect with open space under it (a ledge or a thick slab over the floor): nothing of the ground below touches its bottom line.
func _raised(r: Rect2) -> bool:
	if r.end.y >= 340.0:
		return false
	for g: Rect2 in ground_rects:
		if g != r and absf(g.position.y - r.end.y) <= 1.0 and g.position.x < r.end.x and g.end.x > r.position.x:
			return false
	return true


## Stone corbels under a raised ledge, so it hangs on something (nothing floats).
func _corbels(r: Rect2) -> void:
	var t: Texture2D = tex(String(cfg.get("corbel", "corbel.png")))
	if t == null:
		return
	var xs: Array[float] = [r.position.x + 8.0, r.end.x - 8.0 - float(t.get_width())]
	if r.size.x > 160.0:
		xs.append(roundf(r.position.x + r.size.x * 0.5 - float(t.get_width()) * 0.5))
	for x: float in xs:
		sprite(t, Vector2(x, r.end.y), -6, "Corbel_%d" % int(x))
		_count("corbel")


func _dress_oneway(body: Node) -> void:
	var kind: String = String(body.get_meta(&"kind", "")) if body.has_meta(&"kind") else ""
	for r: Rect2 in _rects(body):
		oneway_rects.append(r)
		if kind == "trapdoor":
			var td: Texture2D = tex(String(cfg.get("trapdoor", "trap_idle.png")) if not r59 else "r59/trap59_idle.png")  # R59Y
			if td != null:
				sprite(td, Vector2(r.position.x + roundf((r.size.x - float(td.get_width())) * 0.5), r.position.y), -5, "Trapdoor_%d_%d" % [int(r.position.x), int(r.position.y)])
				_count("trapdoor")
				if r59 and r.size.x > float(td.get_width()):  # R59Y: the rect's sides the trapdoor's drawing leaves open: timber (N10)
					var side: float = roundf((r.size.x - float(td.get_width())) * 0.5)
					R59Kit.fill(self, Rect2(r.position.x, r.position.y, side, r.size.y), "Trapdoor_fill_l_%d_%d" % [int(r.position.x), int(r.position.y)])
					R59Kit.fill(self, Rect2(r.position.x + side + float(td.get_width()), r.position.y, r.size.x - side - float(td.get_width()), r.size.y), "Trapdoor_fill_r_%d_%d" % [int(r.position.x), int(r.position.y)])
			continue
		if r59:  # R59Y: one continuous timber run (N10)
			R59Kit.planks(self, r)
		else:
			_planks(r)
		_count("oneway")


func _planks(r: Rect2) -> void:
	var plank: Texture2D = tex(String(cfg.get("plank", "plank.png")))
	if plank == null:
		return
	var x: float = r.position.x
	while x < r.end.x:
		var w: float = minf(float(plank.get_width()), r.end.x - x)
		var sp: Sprite2D = sprite(plank, Vector2(x, r.position.y), -5, "Plank_%d_%d" % [int(x), int(r.position.y)])
		sp.region_enabled = true
		sp.region_rect = Rect2(0.0, 0.0, w, float(plank.get_height()))
		x += w
	_count("plank_run")


## A pit (T's mud floor rect, meta kind "pit"): the pit's dark earthen back from the floor line down to the mud, the mud on top of the rect.
func _dress_pit(r: Rect2) -> void:
	var mud: Texture2D = tex(String(cfg.get("mud", "mud.png")))
	var back: Texture2D = tex(String(cfg.get("pit_back", "pit_back.png")))
	var fy: float = FLOOR_LINE
	for lr: Rect2 in ground_rects:
		if lr.position.y > r.position.y - 80.0 and lr.position.y < r.position.y and (absf(lr.end.x - r.position.x) < 1.0 or absf(lr.position.x - r.end.x) < 1.0):
			fy = lr.position.y
	if back != null:
		var bs: Sprite2D = sprite(back, Vector2(r.position.x, fy), -7, "PitBack_%d" % int(r.position.x))
		bs.region_enabled = true
		bs.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		bs.region_rect = Rect2(0.0, 0.0, r.size.x, minf(float(back.get_height()), maxf(0.0, r.position.y - fy + 4.0)))
	if mud != null:
		var ms: Sprite2D = sprite(mud, Vector2(r.position.x, r.position.y - 4.0), -5, "Mud_%d" % int(r.position.x))
		ms.region_enabled = true
		ms.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		ms.region_rect = Rect2(0.0, 0.0, r.size.x, float(mud.get_height()))
	_count("pit")


## Timber posts under every plank layer, down to the next surface below it (a lower layer, the ground, or the view's bottom): the
## layers visibly stand on something (the lead 10:36). Drawn once every layer and ground rect is known.
func _posts(from: int = 0) -> void:
	var post: Texture2D = tex(String(cfg.get("post", "scaffold_post.png")))
	if post == null:
		return
	var solids: Array[Rect2] = oneway_rects.duplicate()
	solids.append_array(ground_rects)
	for li: int in range(from, oneway_rects.size()):
		var r: Rect2 = oneway_rects[li]
		var bx: float = r.position.x + 28.0
		while bx < r.end.x - 20.0:
			var top: float = r.position.y + 8.0
			var bottom: float = 360.0
			for s: Rect2 in solids:
				if s == r:
					continue
				if s.position.y > r.position.y and bx >= s.position.x and bx + float(post.get_width()) <= s.end.x:
					bottom = minf(bottom, s.position.y)
			if bottom > top:
				var sp: Sprite2D = sprite(post, Vector2(bx, top), -6, "Post_%d_%d" % [int(bx), int(top)])
				sp.region_enabled = true
				sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				sp.region_rect = Rect2(0.0, 0.0, float(post.get_width()), bottom - top)
				_count("post")
			bx += 152.0


# ---------------------------------------------------------------- gates

func _dress_gate(g: Node2D) -> void:
	if g == null:
		return
	var ga: GateArt = GateArt.new()
	ga.name = "Gate_%d" % int(g.global_position.x)
	add_child(ga)
	ga.setup(self, g)
	_gates.append(ga)
	_count("gate")


# ---------------------------------------------------------------- plates

func _dress_plate(p: Node2D) -> void:
	if p == null:
		return
	var pa: R58PlateArt = R58PlateArt.new()
	pa.name = "Plate_%d" % int(p.global_position.x)
	add_child(pa)
	pa.setup(self, p)
	_count("plate")


# ---------------------------------------------------------------- trainers

## True when a point (this node's space) lies on the top line of a one-way layer (the drop lesson's patches).
func on_layer(p: Vector2) -> bool:
	for r: Rect2 in oneway_rects:
		if absf(p.y - r.position.y) <= 2.0 and p.x >= r.position.x and p.x <= r.end.x:
			return true
	return false


## Trainers T makes after the dress (a lesson's pieces made when its room starts): dressed, and T's own drawing of them hidden.
func _late_trainers() -> void:
	var fresh: bool = false
	for n: Node in _group(&"r58t_trainer"):
		if not _seen_trainers.has(n.get_instance_id()) and _dressed.has(_room_of((n as Node2D).global_position.x)):
			_r63_room_k = _room_of((n as Node2D).global_position.x)  # R63W: a late piece wears its room's kit too
			_dress_trainer(n as Node2D)
			_r63_room_k = -1  # R63W
			fresh = true
			if r59 and R59Kit.KINDS_HANGING.has(String(n.get_meta(&"kind", ""))):  # R59Y: a late hanging piece gets its frame
				_r59_build_frames(_room_of((n as Node2D).global_position.x))
	if fresh:
		_hide_grey()


func _dress_trainer(t: Node2D) -> void:
	if t == null or _seen_trainers.has(t.get_instance_id()):
		return
	_seen_trainers[t.get_instance_id()] = true
	var ta: TrainerArt = TrainerArt.new()
	ta.name = "Trainer_%s_%d" % [String(t.get_meta(&"kind", "x")), int(t.global_position.x)]
	# setup BEFORE it enters the tree: a kind with no drawing never runs a frame (the trial walk 12:27: 180,000 errors from a TrainerArt
	# whose setup had returned false and whose drawing was never made); it is freed and T's own drawing stays
	if not ta.setup(self, t):
		ta.free()
		return
	add_child(ta)
	_trainers.append(ta)
	_drawn[t.get_instance_id()] = true
	_count("trainer_" + ta.kind)


# R59Y begin: the frames of a room's hanging pieces (rebuilt whole when a late piece arrives)
func _r59_build_frames(k: int) -> void:
	if _r59_frames.has(k):
		var old: Node = _r59_frames[k] as Node
		if is_instance_valid(old):
			old.free()
		_r59_frames.erase(k)
	var hanging: Array = []
	for t: TrainerArt in _trainers:
		if is_instance_valid(t) and R59Kit.KINDS_HANGING.has(t.kind) and _room_of(t.position.x + global_position.x) == k:
			hanging.append(t)
	var was_k: int = _r63_room_k  # R63W: a frame rebuilt later still wears its room's kit
	_r63_room_k = k  # R63W
	var h: Node2D = R59Kit.build_frames(self, k, hanging)
	_r63_room_k = was_k  # R63W
	if h != null:
		_r59_frames[k] = h
		h.set_meta(&"at", _r59_hang_points(k))


func _r59_hang_points(k: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for t: TrainerArt in _trainers:
		if is_instance_valid(t) and R59Kit.KINDS_HANGING.has(t.kind) and _room_of(t.position.x + global_position.x) == k:
			out.append(R59Kit.hang_point(t).round())
	return out


## A room's frames are rebuilt when a hanging piece moved after them (T places a lesson's pieces when its room starts).
func r59_refresh_frames() -> void:
	var rooms: Dictionary = {}
	for t: TrainerArt in _trainers:
		if is_instance_valid(t) and R59Kit.KINDS_HANGING.has(t.kind):
			rooms[_room_of(t.position.x + global_position.x)] = true
	for kv: Variant in rooms.keys():
		var k: int = int(kv)
		if not _dressed.has(k):
			continue
		var h: Node2D = _r59_frames.get(k, null) as Node2D
		var now: Array[Vector2] = _r59_hang_points(k)
		if h == null or not is_instance_valid(h) or (h.get_meta(&"at", []) as Array) != (now as Array):
			_r59_build_frames(k)
# R59Y end


# ---------------------------------------------------------------- foreground (the bottom 30 px only, never over a fighter's feet)

func _dress_fg() -> void:
	for p: Variant in cfg.get("fg", []) as Array:
		var d: Dictionary = p as Dictionary
		var t: Texture2D = tex(String(d.get("png", "")))
		if t == null:
			continue
		sprite(t, Vector2(float(d.get("x", 0)), 360.0 - float(t.get_height())) - global_position, 6, "Fg_%d" % int(d.get("x", 0)))
		_count("fg")


# R63W begin: WORLD > R63 YARD: the three backdrops and the rooms' ground courses (place63.json)
## One band set per group of rooms, each band clipped to its group's rooms (the seam stands behind a gate's arch and pier).
func _r63_build_bands() -> void:
	r63_bands = R63Yard.Bands.new()
	r63_bands.name = "R63Bands"
	add_child(r63_bands)
	var by_id: Dictionary = {}
	for k: Variant in r63_ids.keys():
		by_id[String(r63_ids[k])] = int(k)
	var sets: Dictionary = r63_place.get("sets", {}) as Dictionary
	for sk: Variant in sets.keys():
		var s: Dictionary = sets[sk] as Dictionary
		var lo: int = 1 << 20
		var hi: int = -1
		for rid: Variant in s.get("rooms", []) as Array:
			if by_id.has(String(rid)):
				lo = mini(lo, int(by_id[String(rid)]))
				hi = maxi(hi, int(by_id[String(rid)]))
		if hi < 0:
			continue
		var own: bool = false  # the readers (round 1): a room with its own "bands" shows its own still view of the skyline
		for rid: Variant in s.get("rooms", []) as Array:
			var rc: Dictionary = R63Yard.room_cfg(r63_place, String(rid))
			if by_id.has(String(rid)) and rc.has("bands"):
				own = true
				for b2: Variant in rc.get("bands", []) as Array:
					var t2: Texture2D = tex(String((b2 as Dictionary).get("png", "")))
					if t2 != null:
						r63_bands.add_room(t2, b2 as Dictionary, 640.0 * float(int(by_id[String(rid)])))
						_count("band")
		if own:
			continue
		for b: Variant in s.get("bands", []) as Array:
			var d: Dictionary = b as Dictionary
			var t: Texture2D = tex(String(d.get("png", "")))
			if t != null:
				r63_bands.add(t, d, 640.0 * float(lo), 640.0 * float(hi + 1))
				_count("band")
	r63_bands.place_all()


## The set's light on room k's walls and ground (place63.json sets.<set>.tint; white = none).
func _r63_tint(k: int) -> Color:
	var rc: Dictionary = R63Yard.room_cfg(r63_place, String(r63_ids.get(k, "")))
	var s: Dictionary = (r63_place.get("sets", {}) as Dictionary).get(String(rc.get("set", "")), {}) as Dictionary
	return Color(String(s.get("tint", "#ffffff")))


## [paves, faces] for the room a ground rect starts in ([] = the shipped course): a raised rect (its top above the room's floor) in the kit's raise set.
func _r63_ground(r: Rect2) -> Array:
	var k: int = _room_of(r.position.x + global_position.x)
	var rc: Dictionary = R63Yard.room_cfg(r63_place, String(r63_ids.get(k, "")))
	var g: String = String(rc.get("ground", ""))
	var fl: float = FLOOR_LINE
	for n: Node in _group(&"r58t_lesson"):
		if int(n.get_meta(&"index", -1)) == k:
			fl = float(n.get_meta(&"floor", FLOOR_LINE))
	if r.position.y < fl - 1.0 and String(rc.get("raise", "")) != "":
		g = String(rc.get("raise", ""))
	if g == "":
		return []
	var paves: Array = []
	var faces: Array = []
	for n: int in 6:
		paves.append("res://assets/world/yard63/pave_%s_%d.png" % [g, n])
	for n: int in 4:
		faces.append("res://assets/world/yard63/face_%s_%d.png" % [g, n])
	return [paves, faces]
# R63W end


## The bands of the place: each a Sprite2D placed every frame from the camera's left edge (whole px).
class BandSet:
	extends Node2D

	var sprites: Array[Sprite2D] = []
	var rates: Array[float] = []
	var xs: Array[int] = []
	var wraps: Array[bool] = []

	func add_band(t: Texture2D, d: Dictionary) -> void:
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "Band_" + String(d.get("name", str(sprites.size())))
		sp.centered = false
		sp.texture = t
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = int(d.get("z", -40))
		sp.position.y = float(int(d.get("y", 0)))
		var wrap: bool = bool(d.get("wrap", false))
		if wrap:
			sp.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			sp.region_enabled = true
			sp.region_rect = Rect2(0.0, 0.0, 640.0, float(t.get_height()))
		add_child(sp)
		sprites.append(sp)
		rates.append(float(d.get("rate", 1.0)))
		xs.append(int(d.get("x", 0)))
		wraps.append(wrap)

	func _process(_delta: float) -> void:
		place_all()

	func left_edge() -> float:
		if not is_inside_tree():
			return 0.0
		var ct: Transform2D = get_viewport().get_canvas_transform()
		var p: Node2D = get_parent() as Node2D
		var gx: float = p.global_position.x if p != null else 0.0
		return roundf((ct.affine_inverse() * Vector2.ZERO).x - gx)

	func place_all() -> void:
		var left: float = left_edge()
		for i: int in sprites.size():
			var sp: Sprite2D = sprites[i]
			var shift: float = roundf(left * rates[i])
			if wraps[i]:
				sp.position.x = left
				sp.region_rect.position.x = fposmod(shift - float(xs[i]), float(sp.texture.get_width()))
			else:
				sp.position.x = left + float(xs[i]) - shift


## T's gate drawn (the lead 10:36): a PORTCULLIS IN A STONE ARCH standing on the gate's bottom line, the arch's opening centred on T's
## column (the stone surround is decoration around the collision; its right jamb stands in the next room's first 40 px), a pale stone pier
## over the arch up past the top of the view, and one lamp per repetition on the arch's LEFT jamb at his eye level (12 x 14 in a dark
## housing: cold iron when dark, warm amber with a glow when lit). When T's gate opens the bars RISE into the arch over 20 ticks (whole px,
## clipped at the opening's top) and stay up.
class GateArt:
	extends Node2D

	const RISE_TICKS: int = 20
	const SINK_TICKS: int = 20  ## (the old name, kept for the tests: the same 20 ticks)
	var art: R58TutorialArt = null
	var gate: Node2D = null
	var arch: Sprite2D = null
	var pier: Sprite2D = null
	var body: Sprite2D = null  ## the portcullis
	var lamps: Array[Sprite2D] = []
	var lamp_dark: Texture2D = null
	var lamp_lit: Texture2D = null
	var lamp_next: Texture2D = null  ## the next lamp to light: its housing dimly warm (T 13:40: at the start nothing on the gate counted)
	var rect: Rect2 = Rect2()
	var geo: Dictionary = {}
	var rise: int = 0
	var open_top: float = 0.0  ## the opening's top line (y, this node's space): the bars never draw above it
	var bars_h: float = 0.0

	func setup(a: R58TutorialArt, g: Node2D) -> void:
		art = a
		gate = g
		z_index = -3
		var rs: Array[Rect2] = a._rects(g)
		if rs.is_empty():
			rect = Rect2(g.global_position - a.global_position + Vector2(-12.0, -360.0), Vector2(24.0, 360.0))
		else:
			rect = rs[0]
			for r: Rect2 in rs:
				rect = rect.merge(r)
		geo = a.cfg.get("arch_geo", {}) as Dictionary
		lamp_dark = a.tex(String(a.cfg.get("lamp_dark", "lamp_dark.png")))
		lamp_lit = a.tex(String(a.cfg.get("lamp_lit", "lamp_lit.png")))
		lamp_next = a.tex(String(a.cfg.get("lamp_next", "lamp_next.png")))
		if a.r59:  # R59Y: a cold white-cyan flame, never amber (gold = parry only)
			lamp_lit = a.tex(String(R59Kit.cfg(a).get("lamp_lit", "lamp_lit.png")))
			lamp_next = a.tex(String(R59Kit.cfg(a).get("lamp_next", "lamp_next.png")))
		var at: Texture2D = a.tex(String(a.cfg.get("arch", "arch.png")))
		var pt: Texture2D = a.tex(String(a.cfg.get("pier", "pier.png")))
		var bt: Texture2D = a.tex(String(a.cfg.get("gate", "portcullis.png")))
		var bottom: float = rect.end.y
		var cx: float = roundf(rect.position.x + rect.size.x * 0.5)
		var aw: float = float(geo.get("w", 103))
		var ah: float = float(geo.get("h", 112))
		var ax: float = cx - roundf(float(geo.get("open_x", 26)) + float(geo.get("open_w", 52)) * 0.5)
		var ay: float = bottom - ah
		open_top = ay + float(geo.get("open_top", 4))
		if pt != null:
			pier = _sprite(pt, "Pier", 0)
			pier.region_enabled = true
			var ph: float = minf(float(pt.get_height()), ay + 40.0)
			pier.region_rect = Rect2(0.0, 0.0, minf(aw, float(pt.get_width())), maxf(0.0, ph))
			pier.position = Vector2(ax, ay - ph)
		if bt != null:
			body = _sprite(bt, "Portcullis", -1)
			body.region_enabled = true
			bars_h = float(bt.get_height())
			body.position = Vector2(ax + float(geo.get("open_x", 26)), open_top)
		if at != null:
			arch = _sprite(at, "Arch", 0)
			arch.position = Vector2(ax, ay)
		var need: Variant = g.get(&"reps_needed")
		var n: int = int(need) if need != null else 3
		for i: int in n:
			var sp: Sprite2D = _sprite(lamp_dark, "Lamp%d" % i, 2)
			lamps.append(sp)
		# the lamps on the left jamb, centred on his eye level (y 256 for a floor gate; the opening's middle for a raised one)
		var jx: float = ax + float(geo.get("jamb_x", 2)) + roundf(float(geo.get("jamb_w", 24)) * 0.5)
		var mid: float = bottom - 56.0 if bottom >= 200.0 else bottom + 64.0  # his eye level at a floor gate; on the wall under a raised one
		var step: float = 18.0
		for i: int in n:
			var lw: float = float(lamp_dark.get_width()) if lamp_dark != null else 16.0
			var lh: float = float(lamp_dark.get_height()) if lamp_dark != null else 18.0
			lamps[i].position = Vector2(jx - roundf(lw * 0.5), roundf(mid - float(n - 1) * step * 0.5 + float(i) * step - lh * 0.5))
		_place()

	func _sprite(t: Texture2D, nm: String, z: int) -> Sprite2D:
		var sp: Sprite2D = Sprite2D.new()
		sp.name = nm
		sp.texture = t
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.z_index = z
		add_child(sp)
		return sp

	func state() -> int:
		var s: Variant = gate.get(&"state") if is_instance_valid(gate) else 2
		return int(s) if s != null else 0

	func reps_done() -> int:
		var r: Variant = gate.get(&"reps_done") if is_instance_valid(gate) else 0
		return int(r) if r != null else 0

	func _physics_process(_d: float) -> void:
		var s: int = state()
		if s >= 1 and rise < RISE_TICKS:
			rise += 1
		elif s == 0:
			rise = 0
		_place()

	func _place() -> void:
		if body != null:
			var w: float = float(body.texture.get_width())
			var dy: float = roundf(bars_h * float(rise) / float(RISE_TICKS))
			var vis: float = maxf(0.0, bars_h - dy)
			body.visible = vis > 0.0
			body.region_rect = Rect2(0.0, dy, w, vis)  # the bars slide up into the arch: their top rows vanish at the opening's top
		var done: int = reps_done()
		for i: int in lamps.size():
			lamps[i].texture = lamp_lit if i < done else (lamp_next if i == done and lamp_next != null and state() == 0 else lamp_dark)


## A trainer drawn over T's node (it follows the node every frame, whole px; a swing picks a pre-rotated drawing by angle: never a Godot
## rotation). kinds: mark, block, target, post, sack, redbag, gold, iron, log, pit.
class TrainerArt:
	extends Node2D

	var art: R58TutorialArt = null
	var node: Node2D = null
	var kind: String = ""
	var sp: Sprite2D = null
	var frames: Dictionary = {}  ## state name -> Texture2D
	var angle_sheet: Texture2D = null  ## a swing's pre-rotated drawings side by side (one texture), -90..90 deg in even steps
	var angle_n: int = 0
	var anchor: Vector2 = Vector2.ZERO  ## the drawing's pivot / foot inside it
	var anchors: Dictionary = {}  ## state -> its own anchor ("anchor_<state>" in place.json: the tipped target lies on its side)
	var arm: Sprite2D = null  ## the GoldPost's padded arm, a pre-rotated drawing picked by T's `arm_angle`
	var arm_tex: Texture2D = null
	var arm_n: int = 0
	var arm_root: Vector2 = Vector2.ZERO
	var arm_anchor: Vector2 = Vector2.ZERO
	var jolt: int = 0
	var rope_up: Sprite2D = null  ## a hanging bag's rope carried up out of the view (it hangs from something above the frame)
	var arrow: Sprite2D = null  ## the 'go here' chevron over a lit mark (it bobs 1 px)
	var rim: R59Kit.Rim = null  ## R59Y: the opal rim while the piece is the thing to touch (lit, not done)
	var r63_lamp: Sprite2D = null  ## R63W: a pad's lamp (the readers, round 1)
	const MARK_KINDS: Array[String] = ["mark", "lip", "ledge", "block", "trapdoor", "lever", "crank", "bell", "highmark"]

	func setup(a: R58TutorialArt, n: Node2D) -> bool:
		art = a
		node = n
		kind = String(n.get_meta(&"kind", ""))
		var spec: Dictionary = (a.cfg.get("trainers", {}) as Dictionary).get(kind, {}) as Dictionary
		if a.r59 and (R59Kit.cfg(a).get("trainers", {}) as Dictionary).has(kind):  # R59Y: the one kit's drawing of this kind
			spec = (R59Kit.cfg(a).get("trainers", {}) as Dictionary).get(kind, {}) as Dictionary
		if spec.is_empty():
			return false
		var fset: Dictionary = spec.get("frames", {}) as Dictionary
		var wsuf: String = ""
		if bool(spec.get("by_w", false)) and n.has_meta(&"w"):
			var w: int = int(float(n.get_meta(&"w")))
			if w != 40:
				wsuf = "_%d" % w
				spec = spec.duplicate()
				spec["anchor"] = [w / 2, 5]
		for k: Variant in fset.keys():
			var f: String = String(fset[k])
			var t: Texture2D = a.tex(f.replace(".png", wsuf + ".png")) if wsuf != "" else null
			if t == null:
				t = a.tex(f)
			if t != null:
				frames[String(k)] = t
		var sheet: Texture2D = a.tex(String(spec.get("angle_sheet", ""))) if spec.has("angle_sheet") else null
		if sheet != null:
			angle_sheet = sheet
			angle_n = int(spec.get("angle_n", 31))
		var an: Array = spec.get("anchor", [0, 0]) as Array
		anchor = Vector2(float(an[0]), float(an[1]))
		for k2: Variant in spec.keys():
			var key: String = String(k2)
			if key.begins_with("anchor_"):
				var av: Array = spec[k2] as Array
				anchors[key.substr(7)] = Vector2(float(av[0]), float(av[1]))
		var arm_sheet: Texture2D = a.tex(String(spec.get("arm_sheet", ""))) if spec.has("arm_sheet") else null
		if arm_sheet != null:
			arm_tex = arm_sheet
			arm_n = int(spec.get("arm_n", 31))
			var ar: Array = spec.get("arm_root", [0, -40]) as Array
			arm_root = Vector2(float(ar[0]), float(ar[1]))
			var aa: Array = spec.get("arm_anchor", [48, 48]) as Array
			arm_anchor = Vector2(float(aa[0]), float(aa[1]))
			arm = Sprite2D.new()
			arm.name = "Arm"
			arm.centered = false
			arm.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			arm.z_index = -1
			arm.texture = arm_tex
			arm.region_enabled = true
		z_index = int(spec.get("z", -4))
		sp = Sprite2D.new()
		sp.name = "Drawing"
		sp.centered = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sp)
		if arm != null:
			add_child(arm)  # the arm's texture is set from arm_tex in setup
		if bool(spec.get("rope_up", false)) and not a.r59:  # R59Y: never a rope to the view's top (its frame is drawn: R59Kit)
			var rt: Texture2D = a.tex(String(a.cfg.get("rope_v", "rope_v.png")))
			if rt != null:
				rope_up = Sprite2D.new()
				rope_up.name = "RopeUp"
				rope_up.texture = rt
				rope_up.centered = false
				rope_up.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				rope_up.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				rope_up.region_enabled = true
				rope_up.z_index = -1
				add_child(rope_up)
		if MARK_KINDS.has(kind):
			var at2: Texture2D = a.tex(String(a.cfg.get("arrow_next", "arrow_next.png")) if not a.r59 else String(R59Kit.cfg(a).get("arrow_next", "arrow_next.png")))  # R59Y
			if at2 != null:
				arrow = Sprite2D.new()
				arrow.name = "Next"
				arrow.texture = at2
				arrow.centered = false
				arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				arrow.visible = false
				add_child(arrow)
		if a.r59 and (R59Kit.cfg(a).get("rim_kinds", []) as Array).has(kind):  # R59Y: the opal rim (N7)
			rim = R59Kit.Rim.new()
			rim.setup(a)
			add_child(rim)
		if n.has_signal(&"struck"):
			n.connect(&"struck", _on_struck)
		_place()
		return true

	func _on_struck(_a: Variant = null) -> void:
		jolt = 4

	## A state of T's node: its property when it has one, else its meta (T's pieces carry both for some: `down` is a meta only).
	func _flag(n: StringName) -> bool:
		var v: Variant = node.get(n)
		if v == null and node.has_meta(n):
			v = node.get_meta(n)
		return bool(v) if v != null else false

	func _state() -> String:
		if not is_instance_valid(node):
			return "idle"
		match kind:
			"mark", "lip", "ledge", "block", "trapdoor", "lever", "crank", "bell", "highmark":
				if _flag(&"done"):
					return "done"
				return "lit" if _flag(&"lit") else "idle"
			"target":
				return "down" if (_flag(&"down") or _flag(&"done")) else "idle"
			"iron":
				var b: Variant = node.get(&"bands")
				if b == null and node.has_meta(&"bands"):
					b = node.get_meta(&"bands")
				return "bands%d" % (int(b) if b != null else 3)
			"gold":
				return "tell" if _flag(&"tell") else "idle"
			"thrower":  # R59Y: T's parry thrower (its sling gold in the tell)
				return "tell" if _flag(&"tell") else "idle"
			"shot":  # R59Y: gold = parry; a red shot rolls on the floor
				return "idle" if _flag(&"gold") else "red"
		return "idle"

	func _angle() -> float:
		var a: Variant = node.get(&"angle") if is_instance_valid(node) else 0.0
		if a != null:
			return float(a)
		return node.rotation if is_instance_valid(node) else 0.0

	func _physics_process(_d: float) -> void:
		if jolt > 0:
			jolt -= 1
		_place()

	func _place() -> void:
		if sp == null or not is_instance_valid(node) or art == null:
			visible = false
			return
		var t: Texture2D = null
		var st: String = "idle"
		if angle_sheet != null:
			var deg: float = clampf(rad_to_deg(_angle()), -90.0, 90.0)
			var i: int = clampi(roundi((deg + 90.0) / 180.0 * float(angle_n - 1)), 0, angle_n - 1)
			t = angle_sheet
			var fw: float = float(angle_sheet.get_width()) / float(angle_n)
			sp.region_enabled = true
			sp.region_rect = Rect2(fw * float(i), 0.0, fw, float(angle_sheet.get_height()))
		else:
			st = _state()
			t = frames.get(st, frames.get("idle", null)) as Texture2D
		sp.texture = t
		visible = node.is_visible_in_tree() and t != null
		var shake: float = (1.0 if jolt % 2 == 1 else 0.0) if jolt > 0 else 0.0
		position = (node.global_position - art.global_position + Vector2(shake, 0.0)).round()
		sp.position = -(anchors.get(st, anchor) as Vector2)
		if rope_up != null:
			var above: float = maxf(0.0, position.y + 8.0)  # from the pivot up past the view's top (y 0 of the room)
			rope_up.region_rect = Rect2(0.0, 0.0, 2.0, above)
			rope_up.position = Vector2(-1.0, -above)
		if rim != null:  # R59Y
			rim.follow(sp, _flag(&"lit") and not _flag(&"done") and not _flag(&"down"))
		if arrow != null:
			arrow.visible = st == "lit"
			var bob: float = 1.0 if (Engine.get_physics_frames() / 15) % 2 == 1 else 0.0
			arrow.position = Vector2(-4.0, sp.position.y - 9.0 - bob)
		# R63W begin: the parry room's bigger gold shot (the readers: "one tiny orange dot"), drawn centred on the shot
		if art.r63 and kind == "shot" and t != null and t.get_width() > 8:
			sp.position = -Vector2(roundf(float(t.get_width()) * 0.5), roundf(float(t.get_height()) * 0.5))
		# R63W end
		# R63W begin: the readers (round 1, 3 of 3: "the pale floor bars are unexplained"): a pad wears the gate's own lamp standing on it (dark,
		# the next one dimly warm, lit cold-white once he stood there): the room's lamps, read as lamps
		if art.r63 and kind == "mark":
			if r63_lamp == null:
				r63_lamp = Sprite2D.new()
				r63_lamp.name = "R63PadLamp"
				r63_lamp.centered = false
				r63_lamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				add_child(r63_lamp)
			var lt: Texture2D = art.tex("lamp_dark.png")
			if st == "done":
				lt = art.tex(String(R59Kit.cfg(art).get("lamp_lit", "lamp_lit.png")))
			elif st == "lit":
				lt = art.tex(String(R59Kit.cfg(art).get("lamp_next", "lamp_next.png")))
			r63_lamp.texture = lt
			if lt != null:
				r63_lamp.position = Vector2(-roundf(float(lt.get_width()) * 0.5), sp.position.y - float(lt.get_height()) + 1.0)
				if arrow != null:
					arrow.position.y = r63_lamp.position.y - 9.0 - (1.0 if (Engine.get_physics_frames() / 15) % 2 == 1 else 0.0)
		# R63W end
		if arm != null:
			var aa: Variant = node.get(&"arm_angle")
			var deg: float = clampf(rad_to_deg(float(aa) if aa != null else 0.0), -90.0, 90.0)
			var ai: int = clampi(roundi((deg + 90.0) / 180.0 * float(arm_n - 1)), 0, arm_n - 1)
			var aw: float = float(arm_tex.get_width()) / float(arm_n)
			arm.region_rect = Rect2(aw * float(ai), 0.0, aw, float(arm_tex.get_height()))
			arm.position = arm_root - arm_anchor
